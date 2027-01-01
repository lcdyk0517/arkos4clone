#!/usr/bin/env bash
set -euo pipefail

# ============================================================
# ArkOS4Clone 注入脚本
# 把仓库里的 boot/ rootfs/ roms/ 目录树 rsync 进挂载好的镜像：
#   boot/dArkOS  + boot/ArkOS   -> $MOUNT_DIR/boot
#   rootfs/dArkOS + rootfs/ArkOS -> $MOUNT_DIR/root
#   roms/ (存在时) -> 打包为镜像 /roms.tar，首启解包到扩容后的 p3
# 由 ARKOS_IMAGE_NAME 决定同步策略:
#   *dArkOS*: sync dArkOS，权限 777 / 1000:1000
#   其他    : 先 sync dArkOS 再 sync ArkOS，权限 777 / 1002:1002
# ============================================================

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$SCRIPT_DIR"
MOUNT_DIR="${ARKOS_MNT:-/home/lcdyk/arkos/mnt}"
# 守卫: MOUNT_DIR 为空或根路径时, 后续的 find/rm -rf 会扫到宿主文件系统
if [[ -z "$MOUNT_DIR" || "$MOUNT_DIR" == "/" || ! -d "$MOUNT_DIR/root/usr/lib" ]]; then
  echo "[ERROR] MOUNT_DIR 无效: '${MOUNT_DIR:-空}' (镜像未挂载?)"
  exit 1
fi
UPDATE_DATE="$(TZ=Asia/Shanghai date +%Y%m%d)"
MODDER="kk&lcdyk"

# safe: 尽力而为的操作，失败保留现场并在结尾判定构建失败
FAIL_COUNT=0
safe() {
  if ! "$@"; then
    echo "[WARN] 失败: $*"
    FAIL_COUNT=$((FAIL_COUNT + 1))
  fi
}

# fatal: 关键操作，失败立即中止构建，避免产出损坏镜像
fatal() {
  if ! "$@"; then
    echo "[ERROR] 致命失败: $*"
    exit 1
  fi
}

echo "== 注入前镜像 root 分区剩余空间 =="
df -h "$MOUNT_DIR/root" || true

# boot 分区 (FAT32) 与 root 分区 (ext4) 的 rsync 参数
# root 用 -p 配合 --chmod=D0777,F0777 让落盘内容即为 777，--chown 指定属主
# -c 按校验和比对: ArkOS/dArkOS 两棵树的 mtime 相同 (git checkout)，
# 且 BMP 等文件"同分辨率=同大小"，用 -t 快速比对会漏掉内容不同的覆盖文件
RSYNC_BOOT_OPTS="-rltcD --no-owner --no-group --no-perms --omit-dir-times"
RSYNC_ROOT_OPTS="-rlptcD --omit-dir-times"

echo "== 解压大型文件 (.so.xz / scummvm.xz，已解压则跳过) =="
while IFS= read -r -d '' core_xz; do
  core_so="${core_xz%.xz}"
  # 压缩包是 git 交付物，保留在原地不删；镜像侧由 rsync --exclude 排除
  if [[ ! -f "$core_so" ]]; then
    echo "解压 $core_xz"
    fatal xz -dk -T0 "$core_xz"
  else
    echo "已解压过，跳过 $core_xz"
  fi
done < <(find rootfs \( -name '*.so.xz' -o -name 'scummvm.xz' \) -print0)

sync_boot() {
  fatal sudo rsync $RSYNC_BOOT_OPTS "boot/$1/" "$MOUNT_DIR/boot/"
}

sync_rootfs() {
  # $1: rootfs/ 子目录, $2: 属主 (如 1002:1002)
  fatal sudo rsync $RSYNC_ROOT_OPTS --exclude='/home/ark/.config/retroarch*/cores/*.so.xz' --exclude='/opt/scummvm/scummvm.xz' --chown="$2" --chmod=D0777,F0777 "rootfs/$1/" "$MOUNT_DIR/root/"
}

pack_roms_tar() {
  # roms/ 打包为镜像 /roms.tar (存 p2)，首启 expandtoexfat.sh 扩容 p3 后解包
  # 注意: 解包命令是 tar -xf /roms.tar -C /，成员路径必须带 roms/ 前缀
  # 打包在 /tmp 的临时视图里完成: 项目 roms/ 只放增量 (原 roms.tar 没有的东西)，
  # 原厂骨架在打包时临时合入，不落回项目目录
  if [[ ! -d roms ]]; then
    echo "== 跳过 roms 打包 (无 roms/ 目录) =="
    return 0
  fi
  echo "== 打包 roms/ -> 镜像 /roms.tar =="

  # 首启需要的空 roms 目录与 pymo 扫描器 (源在 rootfs 树内)
  local d
  for d in hbmame native32 bbk flash gametank spmp8000 krkr2 pymo; do
    mkdir -p "roms/$d"
  done
  if [[ ! -f roms/pymo/Scan_for_new_games.pymo && -f rootfs/dArkOS/opt/pymo/Scan_for_new_games.pymo ]]; then
    cp -f rootfs/dArkOS/opt/pymo/Scan_for_new_games.pymo roms/pymo/
  fi


  # 组装打包视图: 项目增量 + 原厂骨架 (首启会重格 p3，骨架必须随 tar 进包)
  # 内容放在 stage/roms/ 下，tar 成员即带 roms/ 前缀
  local stage need_mb avail_mb
  stage="$(mktemp -d -t roms_stage.XXXXXXX)"
  need_mb="$(du -sm roms | cut -f1)"
  avail_mb="$(df -Pm /tmp | awk 'NR==2{print $4}')"
  if (( avail_mb < need_mb + 500 )); then
    echo "[ERROR] /tmp 空间不足: 打包需要约 ${need_mb}MB，仅剩 ${avail_mb}MB"
    exit 1
  fi
  mkdir -p "$stage/roms"

  # 合并顺序: 原厂骨架先进, 项目增量后进 (项目覆盖原厂) --
  # 否则原厂自带的老 PortMaster/PortMaster.sh 会覆盖构建时新下载的版本
  if [[ -d "$MOUNT_DIR/roms" ]]; then
    echo "== 合并原厂 roms 骨架 (仅入包，不落项目目录) =="
    fatal sudo rsync -a --checksum \
      --exclude 'System Volume Information' \
      --exclude 'EUMONBMP.SYS' \
      --exclude '*.CBM' \
      --exclude 'tools/Gamma' \
      --exclude 'tools/ES-logo-changer' \
      --exclude 'tools/PortMaster.sh' \
      \
      "$MOUNT_DIR/roms/" "$stage/roms"/
  fi

  # 原厂 tempthemes 主题包 (若存在): dArkOS 带 freeplay 等 5 主题, ArkOS 为完整 nes-box
  if [[ -d "$MOUNT_DIR/root/tempthemes" ]]; then
    echo "== 合并原厂 tempthemes 主题 (仅入包) =="
    fatal sudo rsync -a "$MOUNT_DIR/root/tempthemes/" "$stage/roms/themes/"
  fi

  # --checksum: 项目必须无条件覆盖原厂 (防同尺寸同 mtime 漏覆盖, 同 logo 事件教训)
  # 主题 (roms/themes, 含完整 es-theme-nes-box + pymo) 随项目增量直接入 tar
  fatal sudo rsync -a --checksum \
    \
    roms/ "$stage/roms"/

  # Gamma / ES-logo-changer 不再随包提供 (双保险: 即使经其他路径混入 stage 也删掉)
  safe sudo rm -rf "$stage/roms/tools/Gamma" "$stage/roms/tools/ES-logo-changer" "$stage/roms/tools/PortMaster.sh"
  # J2ME 模拟器用不到的 JDK 部分: 类库源码 (59M, 供 IDE 和调试器读取)、
  # jmods (79M, 供 jlink 构建自定义运行时; java 本身加载 lib/modules) 与 demo 示例 (6M)
  safe sudo rm -rf "$stage/roms/j2me/jdk/lib/src.zip" "$stage/roms/j2me/jdk/jmods" "$stage/roms/j2me/jdk/demo"

  # -h 解引用符号链接: 设备 exFAT 不支持链接
  # --owner=0 --group=0: 归档属主归一化为 root (否则会把构建机的 uid 写进包里，
  # 设备端 exFAT 不支持 chown，解压时每个文件都会报 Operation not permitted)
  fatal sudo tar -h --hard-dereference --owner=0 --group=0 -cf "$MOUNT_DIR/root/roms.tar" -C "$stage" roms
  fatal sudo chmod 777 "$MOUNT_DIR/root/roms.tar"
  safe sudo rm -rf "$stage"
}

cleanup_stock() {
  # 删除镜像里保留的原厂文件
  safe sudo rm -rf "$MOUNT_DIR/boot/BMPs" "$MOUNT_DIR/boot/ScreenFiles"
  safe sudo rm -rf "$MOUNT_DIR/boot/boot.ini" "$MOUNT_DIR"/boot/*.dtb "$MOUNT_DIR"/boot/*.orig \
    "$MOUNT_DIR"/boot/*.tony "$MOUNT_DIR"/boot/Image \
    "$MOUNT_DIR/boot/WHERE_ARE_MY_ROMS.txt"
  safe sudo rm -f "$MOUNT_DIR/boot/DTB Change Tool.exe"
  safe sudo rm -rf "$MOUNT_DIR/root/opt/system/DeviceType"
  safe sudo rm -f "$MOUNT_DIR/root/opt/system/Change LED to Red.sh"
  safe sudo rm -f "$MOUNT_DIR/root/opt/system/Update.sh"
  safe sudo rm -f "$MOUNT_DIR/root/opt/system/Wifi.sh"
  safe sudo rm -f "$MOUNT_DIR/root/opt/system/Network Info.sh"
  safe sudo rm -f "$MOUNT_DIR/root/opt/system/Enable Remote Services.sh"
  safe sudo rm -f "$MOUNT_DIR/root/opt/system/Disable Remote Services.sh"
  safe sudo rm -f "$MOUNT_DIR/root/opt/system/Change Time.sh"
  safe sudo rm -rf "$MOUNT_DIR/root/opt/system/Advanced/NDS Overlays"
  safe sudo rm -f "$MOUNT_DIR/root/opt/system/Advanced/Change Ports SDL.sh"
  safe sudo find "$MOUNT_DIR/root/opt/system/Advanced" -name 'Restore*.sh' ! -name 'Restore ArkOS Settings.sh' -exec rm -f {} +
  safe sudo rm -f "$MOUNT_DIR/root/opt/system/Advanced/Screen - Switch to Original Screen Timings.sh"
  safe sudo rm -f "$MOUNT_DIR/root/opt/system/Advanced/Reset EmulationStation Controls.sh"
  safe sudo rm -f "$MOUNT_DIR/root/opt/system/Advanced/Fix Global Hotkeys.sh"
  safe sudo rm -f "$MOUNT_DIR/root/etc/emulationstation/es_input.cfg"
  # tempthemes 机制废弃: 主题已随 roms.tar 交付, 镜像不再携带
  safe sudo rm -rf "$MOUNT_DIR/root/tempthemes"
  # Mesa 的 Vulkan 驱动 (panfrost/lvp 等) 都驱动不了本机 GPU (Mali kbase)，加载器却会逐个加载，
  # lvp 还拖进 LLVM，让每个 Vulkan 程序启动多花约 3.6 秒；只留 mali.json
  if [[ -d "$MOUNT_DIR/root/usr/share/vulkan/icd.d" ]]; then
    safe sudo find "$MOUNT_DIR/root/usr/share/vulkan/icd.d" -name '*.json' ! -name 'mali.json' -delete
  fi
  # p3 保持原厂 NTFS 出厂，首启 expandtoexfat.sh 转换为 exFAT 并切换 fstab
  # (fstab.exfat 保留在 boot 分区供首启使用；tempthemes 废弃删除——主题已随 roms.tar 交付)
}

remove_dev_files() {
  # 原厂构建/开发文件: 设备是消费终端, 无任何现场编译场景
  # 头文件 / 内核构建目录
  safe sudo rm -rf "$MOUNT_DIR/root/usr/include" "$MOUNT_DIR/root/usr/src"
  # 静态库 .a (纯链接期产物 ~91M) 与 libtool .la
  # -prune 跳过 modules/firmware 目录; -print0/-0 兼容特殊文件名
  # 注: .pc 与 pkg-config 保留 -- 个别运行时会调用, 且总共 <100KB 无删的价值
  safe sudo find "$MOUNT_DIR/root/usr/lib" "$MOUNT_DIR/root/usr/local/lib" \
    \( -type d \( -name modules -o -name firmware \) \) -prune -o \
    \( -name '*.a' -o -name '*.la' \) -type f -print0 2>/dev/null |
    xargs -0 -r sudo rm -f
  # cmake 开发元数据 (cmake 本体一并删除)
  safe sudo rm -rf "$MOUNT_DIR/root"/usr/lib/*/cmake "$MOUNT_DIR/root"/usr/lib/cmake
  # 交叉编译器/构建工具残留 (/usr/bin, ~25M); 保留原生 pkg-config
  safe sudo rm -f "$MOUNT_DIR/root"/usr/bin/aarch64-linux-gnu-* \
    "$MOUNT_DIR/root"/usr/bin/aarch64-unknown-* \
    "$MOUNT_DIR/root"/usr/bin/c89-gcc "$MOUNT_DIR/root"/usr/bin/c99-gcc \
    "$MOUNT_DIR/root"/usr/bin/cmake "$MOUNT_DIR/root"/usr/bin/ccmake \
    "$MOUNT_DIR/root"/usr/bin/ctest "$MOUNT_DIR/root"/usr/bin/cpack
  # gcc 内部文件 (cc1、crt、libgcc.a); 运行时的 libgcc_s 在 /usr/lib/<arch>
  safe sudo rm -rf "$MOUNT_DIR/root/usr/lib/gcc"
  # Rust 工具链 (含 librustc_driver 与 cargo 约 265M); 只有 rustc/rustdoc/cargo 引用它,
  # Rust 程序的标准库是静态链接的
  safe sudo rm -rf "$MOUNT_DIR/root/usr/lib/rustlib"
  safe sudo rm -f "$MOUNT_DIR/root"/usr/lib/*/librustc_driver-*.so \
    "$MOUNT_DIR/root"/usr/bin/cargo "$MOUNT_DIR/root"/usr/bin/rustc "$MOUNT_DIR/root"/usr/bin/rustdoc \
    "$MOUNT_DIR/root"/usr/bin/rust-clang "$MOUNT_DIR/root"/usr/bin/rust-lld "$MOUNT_DIR/root"/usr/bin/rust-llvm-dwp
  # 原厂构建遗留在 / 下的 meson 源码 (含 .git)
  safe sudo rm -rf "$MOUNT_DIR/root/meson"
  # 软件包文档与 apt 包缓存 (下次 apt update 时 apt 会重新生成)
  if [[ -d "$MOUNT_DIR/root/usr/share/doc" ]]; then
    safe sudo find "$MOUNT_DIR/root/usr/share/doc" -mindepth 1 -delete
  fi
  safe sudo rm -f "$MOUNT_DIR/root"/var/cache/apt/*.bin
}

prune_old_libs() {
  # 清理原厂镜像里的冗余库 (仅镜像构建做；OTA 不动设备上的库)
  local arch_dir dir f b newest real
  local sdl2_keep=" libSDL2-2.0.so.0.3200.10 libSDL2-2.0.so.0.18.2 "
  local lib_dirs=(
    "$MOUNT_DIR/root/usr/lib/arm-linux-gnueabihf"
    "$MOUNT_DIR/root/usr/lib/aarch64-linux-gnu"
  )

  # ---- 1) 库相关垃圾: 原厂遗留的 .bak/.zip/.last (flycast 备份 23M 等) ----
  local junk_dirs=(
    "${lib_dirs[@]}"
    "$MOUNT_DIR/root/home/ark/.config/retroarch/cores"
    "$MOUNT_DIR/root/home/ark/.config/retroarch32/cores"
    "$MOUNT_DIR/root/opt/mupen64plus"
  )
  for dir in "${junk_dirs[@]}"; do
    [[ -d "$dir" ]] || continue
    while IFS= read -r -d '' f; do
      safe sudo rm -f "$f"
      echo "  删除垃圾库文件: ${f#$MOUNT_DIR/root}"
    done < <(sudo find "$dir" -maxdepth 1 \( -name '*.bak' -o -name '*.zip' -o -name '*.last' \) -type f -print0 2>/dev/null)
  done

  # ---- 2) SDL2 历史版本: 每架构保留 0.18.2 (coco/mvem/dragon LD_PRELOAD)
  #         与该目录里最新的一个版本 (64位=0.3200.10 主版本; 32位原厂无
  #         0.3200.10, 保留其最新的 0.3000.10, 首启再由 quirks 换成 0.3200.10) ----
  for arch_dir in "${lib_dirs[@]}"; do
    [[ -d "$arch_dir" ]] || continue
    local keep_newest
    keep_newest=$(ls -1 "$arch_dir" 2>/dev/null | grep -E '^libSDL2-2\.0\.so\.0\.[0-9]+\.[0-9]+$' | sort -V | tail -1)
    local keep=" libSDL2-2.0.so.0.18.2 ${keep_newest:+$keep_newest} "
    for f in "$arch_dir"/libSDL2-2.0.so.0.*[0-9]; do
      [[ -f "$f" && ! -L "$f" ]] || continue
      b="$(basename "$f")"
      [[ "$keep" == *" $b "* ]] && continue
      safe sudo rm -f "$f"
      echo "  删除多余 SDL2: $b"
    done
  done

  # ---- 3) SDL2 soname/dev 链接修复: 原厂链接可能指向刚删除的版本,
  #         重定向到各架构保留的最新版本 (32位=0.3000.10, 64位=0.3200.10) ----
  for arch_dir in "${lib_dirs[@]}"; do
    [[ -d "$arch_dir" ]] || continue
    newest=$(ls -1 "$arch_dir" 2>/dev/null | grep -E '^libSDL2-2\.0\.so\.0\.[0-9]+\.[0-9]+$' | sort -V | tail -1)
    [[ -n "$newest" ]] || continue
    if [[ "$(readlink "$arch_dir/libSDL2-2.0.so.0" 2>/dev/null)" != "$newest" ]]; then
      fatal sudo ln -sfn "$newest" "$arch_dir/libSDL2-2.0.so.0"
      echo "  SDL2 soname 链接修复: libSDL2-2.0.so.0 -> $newest"
    fi
    if [[ "$(readlink "$arch_dir/libSDL2.so" 2>/dev/null)" != "libSDL2-2.0.so.0" ]]; then
      fatal sudo ln -sfn "libSDL2-2.0.so.0" "$arch_dir/libSDL2.so"
      echo "  SDL2 dev 链接修复: libSDL2.so -> libSDL2-2.0.so.0"
    fi
  done

  # ---- 4) 同 base 完全相同的多份实体坍缩为链接链 ----
  # 原厂把本该是符号链接的中间层拷成了实体 (Qt5 三连/solarus/linapple 等)。
  # 仅当组内所有实体内容一致 (cmp 校验) 才转; 保留版本号最长的一份为实体。
  local collapse_dirs=(
    "${lib_dirs[@]}"
    "$MOUNT_DIR/root/opt/solarus"
    "$MOUNT_DIR/root/opt/linapple/libs"
    "$MOUNT_DIR/root/opt/mupen64plus"
  )
  local -A seen_members=()
  for dir in "${collapse_dirs[@]}"; do
    [[ -d "$dir" ]] || continue
    local -A groups=()
    for f in "$dir"/*.so*; do
      [[ -f "$f" && ! -L "$f" ]] || continue
      b="${f##*/}"
      b="${b%%.so*}.so"
      groups["$b"]="${groups["$b"]:+${groups["$b"]}|}$f"
    done
    for b in "${!groups[@]}"; do
      IFS='|' read -r -a real <<< "${groups[$b]}"
      (( ${#real[@]} >= 2 )) || continue
      newest=$(printf '%s\n' "${real[@]}" | sed "s|$dir/||" | sort -V | tail -1)
      keep="$dir/$newest"
      local ok=1
      for f in "${real[@]}"; do
        [[ "$f" == "$keep" ]] && continue
        sudo cmp -s "$f" "$keep" || { ok=0; break; }
      done
      (( ok )) || continue
      for f in "${real[@]}"; do
        [[ "$f" == "$keep" ]] && continue
        safe sudo rm -f "$f"
        fatal sudo ln -sfn "$(basename "$keep")" "${f%/*}/${f##*/}"
        echo "  实体转链接: ${f#$MOUNT_DIR/root} -> $(basename "$keep")"
      done
    done
    unset groups
  done
}

disable_idle_timers() {
  # 掌机上无用的定时器: 每天两次经 Wi-Fi 执行 apt update/upgrade (占用 CPU 并写 SD 卡, 可能在游戏中触发)、
  # dpkg 数据库备份, 以及针对 LVM 上的 ext4 和 XFS 的 scrub (两者都不存在)。
  # fstrim 与 logrotate 保持启用
  local t
  for t in apt-daily apt-daily-upgrade dpkg-db-backup e2scrub_all xfs_scrub_all; do
    safe sudo rm -f "$MOUNT_DIR/root/etc/systemd/system/timers.target.wants/$t.timer"
  done
}

install_portmaster_sudoers() {
  # 不能放进 rootfs/: sync_rootfs 会把文件和 /etc/sudoers.d 都设为 777，sudo 会因此忽略它们
  local f="$MOUNT_DIR/root/etc/sudoers.d/ark_portmaster"
  echo 'Defaults        env_file=/etc/portmaster.env' | fatal sudo tee "$f" >/dev/null
  fatal sudo chown root:root "$f"
  fatal sudo chmod 0440 "$f"
}

if [[ "$ARKOS_IMAGE_NAME" == *dArkOS* ]]; then
  # ============================================================
  # dArkOS (UID=1000)
  # ============================================================
  echo "=== 检测到 dArkOS 镜像：sync dArkOS，权限 777 / 1000:1000 ==="
  CHOWN_USER="1000:1000"

  echo "== sync boot/dArkOS =="
  sync_boot dArkOS

  echo "== sync rootfs/dArkOS =="
  sync_rootfs dArkOS 1000:1000

  # 在打包 roms.tar 之前执行, 避免 root 分区同时容纳这些残留和 tar
  echo "== 删除构建/开发残留 =="
  remove_dev_files
  pack_roms_tar

  echo "== 清理 dArkOS 不需要的文件 =="
  cleanup_stock
  safe sudo rm -f "$MOUNT_DIR/root/etc/systemd/system/batt_led.service"
  safe sudo rm -rf "$MOUNT_DIR/root/opt/system/Advanced/Backup dArkOS Settings"
  disable_idle_timers
  install_portmaster_sudoers
  safe sudo rm -f "$MOUNT_DIR/root/etc/systemd/system/logo.service" \
    "$MOUNT_DIR/root/etc/systemd/system/multi-user.target.wants/logo.service"

  echo "== 设置 dArkOS plymouth 标题 =="
  safe sudo sed -i "/title\=/c\title\=dArkOS4Clone ($UPDATE_DATE)" "$MOUNT_DIR/root/usr/share/plymouth/themes/text.plymouth"

else
  # ============================================================
  # ArkOS (UID=1002)：先 dArkOS 后 ArkOS 分层覆盖
  # ============================================================
  echo "=== 检测到 ArkOS 镜像：先 sync dArkOS 再 sync ArkOS，权限 777 / 1002:1002 ==="
  CHOWN_USER="1002:1002"

  echo "== sync boot/dArkOS + boot/ArkOS =="
  sync_boot dArkOS
  sync_boot ArkOS

  # 腾出空间
  echo "== 节约空间 =="
  prune_old_libs
  safe sudo rm -rf "$MOUNT_DIR/root/opt/ppssppgo"
  safe sudo rm -rf "$MOUNT_DIR/root/opt/hypseus"
  remove_dev_files

  echo "== sync rootfs/dArkOS + rootfs/ArkOS =="
  sync_rootfs dArkOS 1002:1002
  sync_rootfs ArkOS 1002:1002
  pack_roms_tar

  echo "== 清理 ArkOS 不需要的文件 =="
  cleanup_stock
  safe sudo rm -f "$MOUNT_DIR/root/etc/systemd/system/batt_led.service"
  safe sudo rm -f "$MOUNT_DIR/root/etc/systemd/system/ddtbcheck.service"
  disable_idle_timers
  install_portmaster_sudoers
  safe sudo rm -rf "$MOUNT_DIR/root/opt/system/Advanced/Read from SD1 and SD2 for Roms"
  safe sudo rm -f "$MOUNT_DIR/root/opt/system/Advanced/Read from SD1 and SD2 for Roms.sh"
  safe sudo rm -f "$MOUNT_DIR/root/opt/system/Advanced/Switch to SD2 for Roms.sh"
  safe sudo rm -f "$MOUNT_DIR/root/opt/system/Advanced/Switch to main SD for Roms.sh"
  safe sudo rm -rf "$MOUNT_DIR/root/opt/system/Advanced/Video Boot/"
  safe sudo rm -rf "$MOUNT_DIR/root/opt/system/Tools/Gamma/"
  safe sudo rm -rf "$MOUNT_DIR/root/opt/system/Tools/ES-logo-changer/"
  safe sudo rm -f "$MOUNT_DIR/root/usr/local/bin/Read from SD1 and SD2 for Roms"
  safe sudo rm -f "$MOUNT_DIR/root/usr/local/bin/Switch to SD2 for Roms.sh"
  safe sudo rm -f "$MOUNT_DIR/root/usr/local/bin/Switch to main SD for Roms.sh"

  echo "== 删除logo随机 =="
  safe sudo sed -i '/imageshift\.sh/d' "$MOUNT_DIR/root/var/spool/cron/crontabs/root"
  safe sudo rm -f "$MOUNT_DIR/root/home/ark/.config/imageshift.sh"
  safe sudo chown -R $CHOWN_USER "$MOUNT_DIR/root/lib/systemd/system/mpv.service"
  safe sudo chmod 777 "$MOUNT_DIR/root/lib/systemd/system/mpv.service"

  echo "== 设置 ArkOS plymouth 标题 =="
  safe sudo sed -i "/title\=/c\title\=ArkOS4Clone ($UPDATE_DATE)" "$MOUNT_DIR/root/usr/share/plymouth/themes/text.plymouth"
fi

echo "== 注入后镜像 root 分区剩余空间 =="
df -h "$MOUNT_DIR/root" || true
cat "$MOUNT_DIR/root/usr/share/plymouth/themes/text.plymouth"
if (( FAIL_COUNT > 0 )); then
  echo "[ERROR] 注入过程中有 $FAIL_COUNT 个命令失败，镜像可能不完整，构建中止。"
  exit 1
fi
echo "== 完成 =="
