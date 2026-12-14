# phoneME for TrimUI Brick

源码：<https://github.com/magicus/phoneME>，基于提交 `5a13f65cff07b2211b7b867c51ada4bb9c7d4f32`。

这是已经在 Brick 上运行的基础移植：CLDC 1.1、MIDP 2.0、游戏默认 240×320 逻辑画面、RMS 存储、SDL2 手柄输入和 MIDI / WAV / MP3 / OGG 游戏音频与 `Manager.playTone()` 音调输出。

## 独立 SDL2 游戏启动器

从下文的构建输出中选一个 Brick 安装包，将压缩包内的同名目录内容复制到 SD 卡的 `Apps/phoneME/`（掌机上为 `/mnt/SDCARD/Apps/phoneME`）。在系统 Apps 菜单打开 **java模拟器** 即可进入游戏库。更新时保留原有的 `games/`、`userdata/`、`data/`、`launcher.ini` 和自备的 `MiSans-Normal.ttf`。

### Java ME 文件访问

安装目录的 `data/` 是 JSR‑75 FileConnection 的 SD 卡根目录 `file:///E:/`，供 Java ME 应用共享。把 Anyview 用的小说放进 `Apps/phoneME/data/` 或其子目录，再在 Anyview 的文件浏览器里打开 `E:/`。应用的 RMS 存档仍位于各自的 `userdata/` 目录。

FileConnection 支持列目录、读写、创建、重命名、截断和删除文件。文件访问使用 MIDP 的读写权限检查，路径限制在 `data/` 内。自检包含中文文件名和读写回归。

启动器统一使用 **640×480 逻辑坐标**，由 `SDL_RenderSetLogicalSize()` 自动缩放到全屏输出。640×480 屏幕按原尺寸绘制，Brick 的 1024×768 屏幕等比放大 1.6 倍；其他比例的屏幕居中留黑，避免拉伸或裁掉按钮。列表、游戏图标、详情、帮助和配置弹窗均按 640×480 排布，字体为 18/20/22/30 逻辑像素，主列表每页显示 5 项。正文与操作说明采用明亮的白色或浅色，选中项使用亮青色，修改未保存时仍用黄色提示。显示尺寸变化由 SDL2 更新缩放，布局不再按物理屏幕分别计算横纵缩放。

开发预览可设置 `PHONEME_UI_WINDOW_SIZE=640x480`（或 `854x480` 等）以窗口模式启动；掌机正常使用不设置该变量，默认桌面全屏。预览与截图见 `logs/launcher-640/`：已检查 640×480、1024×768 和 854×480，以及中英文、首次启动、配置修改提示和分辨率选择页。854×480 输出的两侧各留黑 107 像素。掌机实测记录为 `logs/launcher-640/device.log`。

大字与高对比度界面预览见 `logs/launcher-readable/`，包含中英文列表、帮助、首次启动、配置与分辨率页，以及 640×480、1024×768 和宽屏输出。

- 默认使用简体中文，菜单、游戏配置、状态提示和操作说明均可切换英文。按 Menu/Guide 或键盘 F3 打开帮助，修改界面语言后立即生效并自动保存。
- 自动扫描 `games/` 当前目录，文件夹排在前面，可逐级浏览子目录。列表显示图标、游戏名称、版本与开发者。右侧详情显示实际运行的 JAR 文件名、开发者、版本、分辨率与配置说明。长文件名会换行或省略，缺少图标时显示占位图。
- 读取 JAR Manifest 和同目录的本地 JAD；JAD 覆盖同名属性。显示名称、PNG 图标、版本、厂商和分辨率。支持 UTF-8 中文、Manifest 折行和大小写 `.jar/.jad` 扩展名。
- 首次启动先选择分辨率和按键；分辨率为单项选择，不再分别编辑宽高。可用左右键切换，或按 A 打开常见尺寸列表：128×128、128×160、132×176、176×208、176×220、208×208、240×320、320×240、240×400、320×480、352×416、360×640、480×640、640×360。按 A 确认尺寸，Start 保存配置。分辨率实际传入 MIDP；未声明时默认建议 240×320。旧配置仍可读取，打开配置页时会选择最近的预设，保存后生效。
- 每个游戏独立保存在 `userdata/游戏名 [标识]/`。仅有标识的旧目录会保留原样，对应游戏会在新目录建立存档。`appdb/` 为 RMS 等运行数据，`config.ini` 为分辨率和 16 个按键映射，`last-run.log` 为最近一次运行日志。同一 JAR 改名或移动后继续使用原数据。不同 JAR 使用不同目录，升级后的 JAR 需自行迁移旧存档。
- 针对旧 CLDC 不支持中文 JAR 路径的问题，启动时生成该游戏目录内的 `game.jar` 副本；原始游戏文件名保持不变。副本也会占用存储卡空间。
- 游戏中按 Menu/Guide 请求正常退出并返回启动器；通过 phoneME 的 AMS 挂断键事件请求退出；活动游戏先调用 `pauseApp()`，再调用 `destroyApp(true)`，让游戏执行退出时的存档与资源清理。等待期间继续处理音频，允许游戏正常关闭播放器。8 秒无响应后发送 SIGTERM，再等 1 秒仍未退出则 SIGKILL；phoneME 自身也有销毁回调超时保护。支持 SDL 标准 Guide 事件及手柄绑定的原始按钮事件，重复事件只发出一次退出请求。Select+Start、F10、键盘 Menu 键及外部关闭使用同一退出流程；卡死或存档逻辑报错时仍无法保证保存。
- 将 JAR 直接复制到 `games/` 或其子目录即可启动，有 JAD 时放在同一目录；不需要额外导入步骤。复制后按 Select 刷新目录，或重新打开启动器。
- X 直接打开所选游戏的配置，仅包含分辨率、按键、恢复默认按键和保存配置。游戏文件和存档由用户自行管理。
- 独立存档不依赖符号链接，兼容 FAT/exFAT 存储卡。

启动器操作：方向键移动，A 打开/启动，B 返回上级或退出，X 游戏配置（文件夹或空目录中打开帮助），L/R 翻页，Select 刷新目录，Menu/Guide 打开帮助与操作说明。设置页使用方向键选择和调整，Start 保存，B 取消。USB 键盘支持方向键、Enter、Escape、X、Tab（设置页保存）、PageUp/PageDown、F5 刷新、F3 帮助；游戏中可按 F10 或键盘 Menu 键退出。

```sh
cd /mnt/SDCARD/Apps/phoneME
./launch.sh                                  # 独立 SDL2 游戏库
./launch.sh /path/to/game.jar                # 独立存档与首次启动设置
./launch.sh /path/to/game.jar com.example.Game # 手动指定 MIDlet 入口类
./launch.sh --manager                        # 原 phoneME 内置应用管理器
./self-test.sh                               # CLDC / SDL / MIDP 自检，自动结束
```

三个机型的游戏内默认按键为方向键对应 MIDP 方向，Y 左软键、A 右软键、X 确认、B 数字 5、L1 `*`、R1 `#`、L2 数字 1、R2 数字 3、L3 数字 7、R3 数字 9、Select 数字 0、Start 数字 2。L3 和 R3 可在三个机型的游戏配置中单独调整。Brick 和 Flip 使用 SDL GameController 的左右摇杆按下事件，Mini 在游戏运行时忽略这两项。已有游戏的映射会保留，旧配置缺少的 L3、R3 会使用默认值。需要采用全部新映射时，选择“恢复默认按键”并按 Start 保存。启动器操作和 Menu/Guide、Select+Start 退出组合键不受游戏映射影响。包含多个入口的 JAR 默认选择 `MIDlet-1`，也可用命令指定入口类。

启动器与所有游戏共用应用目录的 `launcher.ini`，更新程序时保留该文件。首次启动会补齐以下全局属性；切换语言时保留其他属性，并同步保存 `microedition.locale`。游戏在下次启动时读取新的全局属性，独立游戏存档目录不会覆盖它们。可在帮助页切换语言，也可手动配置：

```ini
# 简体中文（默认）/ English
language=zh_CN
# language=en
# -1 自动使用 SDL Guide 绑定；未知手柄可填写原始 Menu 按钮编号
menu_button=-1
microedition.platform=GenericMIDP
microedition.profiles=MIDP-2.0
microedition.configuration=CLDC-1.1
microedition.locale=zh-CN
microedition.encoding=UTF-8
```

`language=zh_CN` 对应 `microedition.locale=zh-CN`，`language=en` 对应 `microedition.locale=en-US`。若手动填写的 locale 与 language 冲突，以界面语言为准，启动时会同步。上述属性在游戏中通过 `System.getProperty()` 读取；默认 UTF-8 编解码也已验证。示例见 `launcher.example.ini`。也可用 `PHONEME_LANGUAGE=en` 临时覆盖语言、`PHONEME_MENU_BUTTON` 覆盖原始 Menu 按钮编号。掌机实测内置手柄的 SDL Guide 绑定为原始按钮 8，程序自动读取该绑定。

Java 堆默认 32 MB，可用 `PHONEME_HEAP_MB` 设置为 8–128 MB。启动器和游戏内文字优先使用应用目录的 `MiSans-Normal.ttf`（掌机已有文件），找不到时回退到包内文泉驿微米黑。可用 `PHONEME_FONT` 指定游戏字体，`PHONEME_UI_FONT` 单独指定启动器字体。MiSans 文件不包含在分发包中；文泉驿授权见 `legal/FONT-LICENSE.txt`。游戏绘字由 ARM32 静态 FreeType 2.14.3 完成，含中文、小中大号、粗体/斜体/下划线、透明度和裁剪支持，最终画面仍经 SDL2 显示。字体只能修复系统绘字缺字，游戏自带图片字库或自身错误编码不受其影响。

游戏调用 `Runtime.totalMemory()` 时统一得到 7 MiB（7,340,032 字节），用于兼容《宠物王国6-烈火》等根据报告堆大小识别设备的游戏。实际堆仍由上面的设置决定。`Runtime.freeMemory()` 仍返回实际可用内存，因此可能超过 7 MiB。

## 测试

```sh
python3 tests/test_library.py   # ZIP/JAD 解析、配置隔离、缓存校验、存档保持、分辨率预设和默认按键
python3 tests/test_settings.py  # 默认中文、语言/locale 同步、全局属性保持与配置异常
```

实机启动器测试已验证中文 JAD 名称和版本、图标、子目录浏览、176×208 的实际 Canvas 尺寸、按游戏保存的重映射（UP → 数字 2）、RMS 写入和游戏退出返回。两份独立测试 JAR 的 RMS 计数分别为 2 和 1，确认同一游戏重启保留存档且不会串档；Java 端也已读取 JAD 覆盖的版本 9.9。自检还验证了 Java 端 Manifest 属性、Nokia 绘图与旋转。日志与截图在 `logs/`。中文字体测试验证了 MiSans 字形、字宽、12/16/20 像素字号、透明度、颜色及裁剪。

Guide 正常退出测试见 `logs/guide-save-device.log`、`logs/guide-save-modes.log`：`destroyApp(true)` 内延迟 1.5 秒、关闭 MIDI 播放器后写入 RMS，重启计数从 0→1→2→3；标准 Guide、原始 Menu 和 Select+Start 均正常保存，暂停 VM 则约 9 秒后强制结束。《珍宝塔》使用独立测试存档实测，Guide 退出时 `game.db` 从 40 字节增至 920 字节，重启后恢复关卡，见 `logs/treasure-guide-save.log`。测试源码为 `tests/midp/ExitSaveSmoke.java`，用 `scripts/build-tests.sh` 构建。

实机也已验证：首次默认中文，切换英文后重启仍为英文，再切回中文；标准 Guide 与原始按钮事件均能返回启动器，暂停测试 VM 后仍可强退。结果见 `logs/launcher-device-languages.log`、`logs/guide-exit-test.log`，界面截图在 `logs/launcher-device/`。

## 架构

三个掌机共用 ARM32 CLDC 1.1 / MIDP 2.0 核心。原 phoneME 虚拟机依赖 32 位对象和指针布局。Brick 的内核已实测支持 `CONFIG_COMPAT=y`，可直接运行 ARM32 静态程序。

- AArch64 启动器 `bin/phoneme-launcher` 读取 JAR、JAD 和逐游戏配置，为本次运行启动 `bin/phoneme-sdl`，并在游戏退出后恢复游戏库。
- AArch64 前端 `bin/phoneme-sdl` 启动所选 VM 模式的 ARM32 静态程序 `bin/runMidlet`。CLDC 执行 Java 字节码，MIDP 提供画布、RMS 和多媒体接口。
- VM 通过共享内存传送 RGB565 画面，通过管道收取输入并提交提示音。MMAPI 使用共享区和命名管道与前端交换媒体数据、命令和事件。SDL2 负责显示、手柄及 48 kHz 单声道 S16 音频混音。
- AArch64 子进程 `bin/phoneme-m3g` 和 `bin/phoneme-micro3d` 分别处理 JSR-184 和 MascotCapsule V3。它们通过本地 socket 和共享内存与 VM 通信，使用系统 PowerVR EGL/GLES 离屏渲染，再将画面交回 MIDP。
- 实机视频驱动为 SDL `mali`，音频驱动为 SDL `alsa`。

## 构建

### 三个机型共用的宿主工具

在 Linux amd64（含 WSL）上构建。准备 Bash、GNU Make、Python 3、Perl、gawk、zip/unzip、tar、flock 和 GCC/G++ 9。构建核心及测试 JAR 时，宿主须能运行 i386 ROM 生成器和预验证器。

已有 `tools/sysroot/` 和 `tools/jdk7/` 时可直接构建。首次从 Git 或源码包构建，可在 Ubuntu 20.04 amd64 配好 GCC/G++ 9 和软件包源后运行 `./scripts/bootstrap-tools.sh`。它使用 apt、dpkg-deb 和 curl 下载并解包公共 ARM32 工具链、宿主库与 Zulu OpenJDK 7。各掌机的设备工具链、库和头文件需另行准备。源码包包含 `tools/arm32/` 与 `tools/host32/` 包装脚本。MIDP 自动使用附带源码构建静态 FreeType。

### Brick 构建命令

从源码根目录执行。无参数时依次构建 PCSL、CLDC、MIDP、SDL2 前端、两个 3D 子进程和自检 JAR，并生成安装包和源码包。

```sh
./scripts/build-trimui.sh --vm c
./scripts/build-trimui.sh --vm asm
./scripts/build-trimui.sh --vm jit
./scripts/build-trimui.sh --help
```

| 参数 | Brick 默认值 |
|---|---|
| `--toolchain` | `/mnt/d/baiduyun/home/arm10.3`，其中 `bin/` 提供 `aarch64-none-linux-gnu-gcc` 和 `g++` |
| `--lib-dir` | `/mnt/d/baiduyun/home/lib-trimui` |
| `--sdl-include` | `/mnt/d/baiduyun/home/arm11.2/aarch64-none-linux-gnu/include/SDL2` |
| `--graphics-include` | SDL2 头文件目录的上一级 |
| `--sysroot` | GCC 自带的 sysroot |

SDK 放在其他位置时，可通过以下命令指定 C/C++ 编译器和依赖路径。

```sh
./scripts/build-trimui.sh \
  --cc /opt/brick-sdk/bin/aarch64-none-linux-gnu-gcc \
  --cxx /opt/brick-sdk/bin/aarch64-none-linux-gnu-g++ \
  --lib-dir /opt/brick-sdk/device-lib \
  --sdl-include /opt/brick-sdk/include/SDL2 \
  --graphics-include /opt/brick-sdk/include
```

`--toolchain` 可一次指定 C/C++ 工具链目录，并将 SDL2 头文件默认位置改为该工具链的 `aarch64-none-linux-gnu/include/SDL2`。`--sysroot` 可覆盖编译器 sysroot，并从其 `usr/include/SDL2` 查找头文件。显式的头文件参数优先。

依赖目录需提供同架构的 SDL2、SDL2_ttf、SDL2_image 和 zlib 共享库，可使用 SONAME 文件（例如 `libSDL2-2.0.so.0`），或每个 SONAME 对应一个带完整版本号的文件。Brick 的 3D 构建需要可链接的 `libEGL.so`、`libGLES_CM.so`、`libGLESv2.so` 和 EGL/GLES 头文件。运行时由掌机系统提供共享库和图形驱动。覆盖安装时请删除旧版在应用 `lib/` 内留下的 `.so` 和 `.so.*` 文件。

### VM 模式和输出

三个机型使用相同的 `--vm` 参数。省略参数默认选 `c`，也可设置 `PHONEME_VM=asm` 或 `PHONEME_VM=jit`。

| 模式 | Java 执行方式 | CLDC 输出目录 | MIDP 输出目录 | Brick 安装包 |
|---|---|---|---|---|
| `c` | 原 C 解释器 | `build/cldc/linux_trimui/dist/` | `build/midp/` | `dist/phoneME-brick.tar.gz` |
| `asm` | ARM 汇编解释器，默认关闭 JIT | `build/vm/asm/cldc/linux_arm/dist/` | `build/vm/asm/midp/` | `dist/phoneME-brick-asm.tar.gz` |
| `jit` | ARM 汇编解释器，默认编译热点方法 | `build/vm/jit/cldc/linux_arm/dist/` | `build/vm/jit/midp/` | `dist/phoneME-brick-jit.tar.gz` |

`cldc_vm` 位于 CLDC 输出的 `bin/`，`runMidlet` 位于 MIDP 输出的 `bin/arm/`。打包后两者都在安装目录的 `bin/`。直接运行 `asm` 或 `jit` 版 VM 时，可在 JAR 或类名之前传入 `+UseCompiler` 或 `-UseCompiler` 临时切换，启动器使用包内的默认模式。

自检 JAR 输出到 `build/`（C 版）、`build/vm/asm/tests/` 或 `build/vm/jit/tests/`，打包后位于安装目录的 `tests/`。

核心已构建时，可用 `--vm jit --reuse-vm` 等组合复用对应模式的 PCSL、CLDC 和 MIDP。修改核心后执行完整构建。`--no-package` 跳过自检 JAR 和压缩包。单独调用 `scripts/build-all.sh`、`scripts/build-tests.sh` 或 `scripts/package.sh` 时，通过 `PHONEME_VM` 选择同一模式。

Brick 的 SDL2 前端和 3D 构建输出为 `build/sdl/` 与 `build/m3g/`，供三个 VM 模式共用。源码包为 `dist/phoneME-trimui-source.tar.gz`，包含三种模式的构建脚本。安装包和源码包均附 `.sha256`。

## 已验证与当前范围

Nokia 绘图兼容层按 [Nokia UI API 文档](https://nikita36078.github.io/J2ME_Docs/docs/Nokia_UI_API_1_1/com/nokia/mid/ui/DirectGraphics.html) 实现当前需要的接口，包含旋转、像素格式及多边形测试；震动和背光接口不控制掌机硬件。

实机通过：CLDC 整数和长整数计算、浮点计算与格式化、字符串、对象分配、GC、线程；MIDP 画布、SDL 输入路径、RMS 读写、`AlertType` 经 `Manager.playTone` 到 SDL 音频混音；SDL 独立显示、事件和音频设备自检。测试源码在 `tests/`，日志与截图在 `logs/`。

Brick 上已对照测试 C 解释器、ARM 汇编解释器和 JIT。《都市摩天楼》的 JIT 关卡和存档恢复复测见 `logs/arm-jit-trimui-city-resume.log`，性能数据见 `logs/arm-jit-trimui-benchmark.log`。

ARM32 JIT 对变量整数除法和取余使用 A32 硬件除法，启用条件为 Linux 报告 `HWCAP_IDIVA`。不支持的设备自动走软件例程。设置 `PHONEME_ARM_SOFT_DIVIDE=1` 可强制软件路径，便于对照。在 TrimUI Brick 上，`JitDivisionSmoke` 的 200 万次混合除法和取余循环中位数从旧版的 386 ms 降至 167 ms。该用例还验证负数、整数最小值溢出规则和两种除零异常，可用 `bin/cldc_vm +UseCompiler -cp tests/brick-smoke.jar JitDivisionSmoke` 运行。

2D 绘图走 RGB565。不透明图片区域按行批量复制，同图重叠由 `memmove` 按正确方向处理。横竖实线直接裁剪，斜实线的 Bresenham 循环用像素偏移递进。FreeType 字形先与绘图区求交，再在不透明目标上用固定分母混色。VM 向共享帧缓冲发布局部刷新时仅复制指定区域，SDL 前端仍读取完整快照。

`scripts/build-tests.sh` 构建 `tests/brick-graphics-2d-perf.jar`，可在独立测试存档环境下用 `bin/phoneme-sdl tests/brick-graphics-2d-perf.jar Graphics2DBench` 运行。基准覆盖图片区域复制、重叠复制、混合线条和中英文文字，输出各项耗时和像素校验值，并在画布上触发一次局部刷新。

TrimUI Brick 实机用相同 JIT 和 MiSans 字体交替运行旧版与优化版，各三次取中位数。图片区域复制 118 → 88 ms，重叠复制 1758 → 151 ms，混合线条 79 → 54 ms，中英文文字 2444 → 613 ms。像素校验值和共享帧缓冲局部刷新结果一致。日志见 `logs/trimui-2d-opt-device.log`。

已实现 MMAPI 音频 Player 子集；支持 MIDI、WAV、MP3、OGG，但不支持 AMR、MMF、视频、录音、MIDIControl 或厂商音频 API。已补充本批游戏用到的 Nokia FullCanvas、DirectGraphics 部分接口；已接入 JSR-184 / M3G 1.1；已接入 MascotCapsule V3；厂商扩展仍按游戏逐项验证。`sms://` 支持离线模拟。文本和二进制短信的 `send()` 在本地返回成功，不访问网络或调制解调器。依赖短信回执的流程仍无法完成。联网与大规模游戏兼容性尚未测试。ARM32 VM 静态链接 glibc，DNS 解析可能仍需要相应 ARM32 NSS 库。

phoneME 的授权与版权文件见 `phoneME/legal/`；包内 SDL2 和 zlib 来自提供的设备库目录。

## 游戏兼容性记录

《荒岛余生》（`SimsCastaway`）暴露了 ARM JIT 融合乘加字节码后，公共表达式缓存少记录已消耗字节码的问题。现按完整消耗范围记录表达式，保留 JIT 和公共表达式优化。自检中的 `JitFoldedExpressionSmoke` 覆盖重复数组索引与乘加融合，验证固定校验值。

本次直接测试了掌机原有 `games/` 中的 11 个 JAR。已修复中文路径导致入口类找不到、Java 堆过小、Manifest 属性未加载及部分 Nokia UI 类型缺失。

`珍宝塔.jar` 所需的 `com.mascotcapsule.micro3d.v3` 已实现，实机已进入 3D 关卡；详见下方 MascotCapsule V3 记录。`都市摩天楼.jar` 所需的 `javax.microedition.m3g` 已提供，实机兼容情况见下方 JSR-184 记录。启动器会在上次失败的游戏详情中显示相关 3D 接口提示。启动阶段没有异常也不等于完整通关测试；音乐、网络与收费/短信相关流程不在已验证范围。

本软件部分基于 FreeType Team 的工作（https://freetype.org）。FreeType 的授权见 `legal/FreeType-FTL.txt`，源码压缩包随源码包提供。

当前配置回归已验证：14 个分辨率预设、新默认十个游戏按钮的 SDL 按下/释放事件、176×220 选择后保存和重启读取；实机 Canvas 为 176×220。详见 `logs/config-runtime-test.log`、`logs/config-resolution-device.log`。

全局属性实机回归见 `logs/global-properties-device.log`：中文和英文 UI 分别对应 Java locale `zh-CN` / `en-US`，平台 `GenericMIDP`、MIDP-2.0、CLDC-1.1、UTF-8 均与全局配置一致，默认中文 UTF-8 字节与 Reader 往返通过。

UTF-8 解码遇到非法字节时输出替代字符，并从下一个有效字节继续。《麦兜欢乐斗地主》的情景模式配置混有 GBK 注释，仍可读取其中的 ASCII 数字和分隔符。全局编码继续为 UTF-8。

### VM 画面限帧

三个机型的 C 解释器、ARM 汇编解释器和 JIT 默认将 VM 屏幕提交限制为 60 FPS。在应用根目录的 `launcher.ini` 设置 `frame_limit=30` 可改为 30 FPS，`frame_limit=0` 关闭限帧；支持 1–120。修改后重新进入游戏生效，切换界面语言会保留该值。环境变量 `PHONEME_FPS` 优先，例如 `PHONEME_FPS=0 ./launch.sh` 可用于不限帧对照。

限帧在 VM 提交完整屏幕之前等待，使用单调时钟并处理计时器信号中断。第一帧立即提交；绘制慢于上限时不额外等待，长暂停后不突发补帧。等待期间保留上一张完整画面供 SDL 显示。离屏 Image/M3G 绘制和后台 MIDI 合成不受这项限帧控制。

SDL 游戏窗口在收到新帧或窗口需要重绘时提交画面。等待期间继续处理手柄和音频请求。这样低帧率游戏的旧画面不会重复等待垂直同步，减少新帧到达后的呈现延迟。

`Graphics.drawRegion` 会把请求宽高限制在源图尺寸内，并跳过空区域、越界裁图和其他无效请求。这样《雷电战机（精装升级版）》等游戏传入负宽度时，后续菜单仍可绘制。《雷电战机》使用 320×240。

《都市摩天楼》的纯 2D 安放位置界面会在循环末尾调用 `Thread.yield()`，没有主动睡眠，并将最近 8 帧耗时的整数平均值用作动画步长。Flip 上不限帧时实测每秒约 1100 次屏幕提交，时间步长容易截断为 0；提交限帧用于避免这种高速运行下的动画计时兼容问题。

### 游戏音频

`Manager.createPlayer(InputStream, type)` 可读取 JAR 内音频，`type=null` 时按文件头识别。
也支持 `resource:/路径` 和 `device://tone`；HTTP 会完整读取后播放，不提供流式播放。
播放器支持 realize/prefetch/start/stop/deallocate/close、有限/无限循环、微秒媒体时间、定位、VolumeControl 音量/静音，以及 STARTED、STOPPED、END_OF_MEDIA、VOLUME_CHANGED、CLOSED 事件。事件由 Java 工作线程分发，可在结束回调中关闭播放器。
ToneControl 支持音符、休止、节奏、分辨率、音量、块和重复。

ARM32 VM 只提交媒体数据和控制命令；AArch64 前端通过同一个 SDL2 音频回调混合最多 16 个播放器及提示音。
MIDI 使用 TinySoundFont 和共享的 TimGM6mb 音色库。符合缓存预算的曲目由 SDL2 后台线程分块合成为 PCM。音频回调在预缓冲就绪后播放，并在跳转到尚在合成的位置时等待该段样本。关闭播放器会取消未完成的合成任务，完整的曲目缓存可供下一次加载复用。单曲上限为 8 MiB，缓存总预算为 24 MiB。超过预算或无法启动后台合成时使用实时合成。Brick、Flip 和 Mini 的三种 VM 模式共用这条音频路径。
WAV 用 SDL2 解码，MP3 用 minimp3，OGG Vorbis 用 stb_vorbis，AMR-NB 用静态链接的 OpenCORE AMR 0.1.6；PCM 音效会预解码到内存。AMR-NB 支持标准 `#!AMR` 文件头、8 种语音码率、SID 和无数据帧，以 8000 Hz 单声道解码后转换到 SDL 输出频率，共用音量、循环、定位和混音。`audio/amr` 已列入 MMAPI 支持列表，`type=null` 也可自动识别。暂不支持 AMR-WB、3GP 容器和编码。

`scripts/build-sdl.sh` 自动运行 `scripts/build-amr.sh`，用所选机型的交叉编译器从随项目提供的源码构建 AMR-NB 解码器，不需要掌机提供 AMR 动态库。C、ARM 汇编解释器和 JIT 共用前端实现。可用 `scripts/make-amr-fixture.py`（需宿主 OpenCORE AMR 编码库）重新生成原创测试音频。
单个编码文件上限 8 MiB、单个 PCM 缓冲上限 32 MiB、全部 PCM 合计 64 MiB；不支持的文件或超限会抛 MediaException。
`realize()` 只进入可访问元数据与控制的状态，不占用 SDL 播放通道；`prefetch()` 或 `start()` 才分配解码与播放资源，因而支持《钻石狂潮》这类一次初始化 21 段音频的游戏。16 通道上限只约束同时占有播放资源的播放器。
暂停保留播放位置，deallocate 释放后可再次预取；游戏正常退出或 Menu/Guide 退出完成后关闭音频设备并删除该次运行的临时媒体文件。

第三方源码与许可证在 `third_party/audio/`：
[TinySoundFont / TinyMidiLoader](https://github.com/schellingb/TinySoundFont)（MIT）、
[minimp3](https://github.com/lieff/minimp3)（CC0）、
[stb_vorbis](https://github.com/nothings/stb)（MIT / public domain）、
[OpenCORE AMR](https://sourceforge.net/projects/opencore-amr/)（Apache-2.0，仅 AMR-NB 解码器）、
[TimGM6mb](https://packages.debian.org/bookworm/timgm6mb-soundfont)（GPL-2）。
原始音色库包位于 `downloads/timgm6mb-soundfont_1.3-5_all.deb`，运行包附带对应许可。

音频测试 `tests/midp/AudioSmoke.java` 使用原创测试音频，覆盖五种格式、并发混音、暂停、定位、循环、静音、回调关闭、ToneControl、无效文件和初始化 21 个播放器后播放末尾 BGM 的场景。`tests/amr_decoder.c` 另覆盖 AMR-NB 的全部语音模式、SID/无数据帧、损坏文件和解码大小上限。
`tests/audio_backend.c` 可配合 ASan/UBSan 在 SDL dummy 音频设备下验证混音与释放；实机完整回归日志在 `logs/audio-full-runtime.log`，均通过；《宠物王国4》选择开启音乐后已验证 MIDI 合成与 SDL 输出，以及 Guide 退出，日志在 `logs/audio-pet4-music.log`。

《钻石狂潮》音频修复：游戏会预先 realize 21 个 MIDI Player，旧实现提前占满 16 个通道，导致后面的 BGM 无法使用。
现已改为 prefetch/start 时才占用通道；21 个播放器初始化、末尾 5 个播放/释放/重播及完整实机回归均通过（`logs/diamond-audio-regression.log`）。
320×240 实机流程已进入第一关，启动 BGM 和关卡 BGM 均有解码及非零 SDL 采样输出（`logs/diamond-audio-after.log`，截图 `logs/diamond-after.png`）。

游戏配置底部的 Start 提示：普通配置显示“保存并退出”，分辨率或按键与已保存值不同时变黄，恢复原值后恢复普通颜色；首次启动配置显示黄色“保存并启动”。英文界面同步显示 Save and exit / Save and launch。

目录浏览：从子目录按 B 返回父目录时，重新定位到刚才进入的文件夹，并自动恢复对应列表页；多层目录逐级返回同样保持定位。

Brick 丝印按键适配：SDL GameController 的 A/B、X/Y 在输入入口统一对调，启动器和游戏前端共用这一步转换。界面提示及每游戏按键配置均按掌机丝印名称解释：A 确认、B 返回、X 游戏配置；游戏默认 Y 左软键、A 右软键、X 确认、B 数字 5。`PHONEME_TEST_KEYS` 也按丝印名称解释。

### JSR-184 / M3G

使用 Nokia 开源 M3G 引擎，来源固定在 `third_party/m3g-upstream/UPSTREAM.txt` 所记录的 J2ME-Loader 提交。Java API 已适配 CLDC 1.1，包含场景图、即时绘制、纹理、材质、光照、雾、深度、动画、MorphingMesh、SkinnedMesh、射线拾取与 M3G 文件加载。系统属性 `microedition.m3g.version=1.1`。

VM 为 ARM32，掌机的 `libEGL.so` / `libGLES_CM.so` 为 AArch64，因此由首次使用 M3G 时启动的 `bin/phoneme-m3g` 管理 GLES 1.1 上下文和原生对象。固定宽度本地 socket 协议传输控制消息，数组与像素默认通过 16 MB 共享映射传递；共享映射不可用时自动回退到按读写方向传输的 socket。Java 数组直接复制到共享区，helper 使用对齐的数组视图，省去中间数组副本。只读输入不再传回 VM；会部分写入的输出数组保留原始尾部，避免破坏游戏数据。Graphics / Image 目标在绑定时保存 2D 内容，释放时回写；SDL2 继续统一管理屏幕、输入和音频。每个游戏使用独立引擎进程，游戏退出、Menu 退出或 VM 结束均会清理引擎。CLDC 无对象终结器，通过弱引用定期回收原生对象。

M3G 的 Java 画面数组、RPC 缓冲区与 helper 绑定目标缓冲区会复用。常见分辨率的内存目标使用一次整块 `glReadPixels()` 代替多次约 16 KB 的分块回读；大目标的回读暂存限制为 4 MB。该路径依靠同步回读完成 GPU 等待，省去前置的重复 `glFinish()`；其他目标保留原有同步。仍在 `releaseTarget()` 时回写画面，继续支持 2D/3D 交替绘制。所有原生调用保持同步，异常在原调用处抛出，没有延迟到下一帧。

实机固定基准 `tests/midp/M3GPerf.java`：240×320 离屏 3D 加 2D 叠加，不限帧；同一 JAR 在优化前后各运行三次，取中位数。180 帧从 6517 ms 降到 5060 ms，即 **27.6 → 35.6 FPS（约 +29%）**；6000 次矩阵操作从 764 ms 降到 616 ms（耗时约 -19%）。这是固定工作量基准，不代表每个游戏都会有相同提升。原始日志为 `logs/m3g-bench-before.log`、`logs/m3g-bench-before-repeat.log`、`logs/m3g-bench-final.log`，汇总为 `logs/m3g-opt-summary.json`。`scripts/build-tests.sh` 构建 `tests/brick-m3g-perf.jar`（发布包内路径），在单独的测试 MIDP_HOME 下用 `bin/phoneme-sdl tests/brick-m3g-perf.jar M3GPerf` 运行即可。

优化回归见 `logs/m3g-opt-regression.log`：共享内存和 socket 回退均通过纹理、深度、裁剪、背景保留、不同尺寸目标、Image2D、数组尾部、压缩资源、GC 与异常即时返回检查。最终 VM 的 M3G、MascotCapsule 与 Guide 销毁回调存档检查见 `logs/m3g-opt-final-regression.log`；《都市摩天楼》已重新进入 3D 搭楼关卡并正常退出，见 `logs/m3g-opt-city.log`、`logs/m3g-opt-city.png`。可设置 `PHONEME_M3G_NO_SHM=1` 强制回退；`PHONEME_M3G_PROFILE=1` 启用 RPC 流量、等待时间和引擎各操作的耗时统计，默认关闭。

`scripts/build-sdl.sh` 自动调用 `scripts/build-m3g.sh`；后者也可单独执行。额外编译依赖为对应 AArch64 的 C++ 编译器、EGL/GLES 头文件和设备库，支持 `AARCH64_CXX` 覆盖。运行时使用掌机 `/usr/lib` 的 EGL/GLES 驱动；不替换系统图形驱动。修改过的适配文件、原始引擎与 EPL-1.0 许可证均随源码包提供。

实机 `PowerVR Rogue GE8300 / OpenGL ES-CM 1.1` 已通过：矩阵与逆矩阵、动画、顶点数组、场景引用与复制、拾取、三角形和背景像素、深度遮挡、纹理、2D 裁剪保留、Image2D 离屏绘制、异常传递与 GC 后的原生引用保持。另通过压缩 M3G 资源、用户参数、字节数组偏移加载、即时节点绘制与仅清除深度时的 2D 背景保留。测试为 `tests/midp/M3GSmoke.java`，设备日志为 `logs/m3g-full-regression-device.log`。《都市摩天楼》已进入搭楼关卡，实机截图为 `logs/m3g-city-play.png`，运行及 Guide 强退清理记录为 `logs/m3g-city-play-device.log`。未进行 JSR 官方 TCK 认证，不能据此保证所有 3D 游戏兼容或达到固定帧率。

### MascotCapsule V3

实现 `com.mascotcapsule.micro3d.v3`，基于 J2ME-Loader 的 Apache-2.0 开源兼容实现，固定来源见 `third_party/micro3d-upstream/UPSTREAM.txt`。支持 Figure / ActionTable / Texture、定点向量和仿射变换、MBAC v2–v5、MTRA v2–v5、8 位索引 BMP、骨骼动作、模型图案、透视与平行投影、图元和命令列表、光照、Toon 与球面贴图，以及透明色、混合和深度测试。资源构造方法从当前游戏 JAR 读取文件。

CLDC 端保留模型、动作解析和渲染流程，使用 `pm.micro3d` 内部缓冲区兼容层；本地 socket 将 GLES 调用与批量骨骼变换发送给独立 AArch64 进程 `bin/phoneme-micro3d`。该进程使用掌机 `/usr/lib/libEGL.so` 和 `/usr/lib/libGLESv2.so`，申请 GLES2 上下文。实机驱动报告 PowerVR Rogue GE8300 / OpenGL ES 3.2；渲染器使用 GLES2 API 与 GLSL ES 1.00。SDL2 继续管理屏幕呈现、按键和音频。VM 结束或 Guide 强退时自动清理渲染进程。

Graphics 绑定及释放支持与 MIDP 2D 内容混合，支持同色 2D 覆盖和 3D/2D/3D 交错绘制；像素转换在 ARM32 原生代码中执行。纹理 dispose 会释放 GPU 对象；模型和动作 dispose 释放解析数据引用。`scripts/build-trimui.sh` 会通过 `build-sdl.sh` 构建该引擎，也可单独执行 `scripts/build-micro3d.sh`。适配源码位于 `phoneME/midp/src/micro3d/`；`port/micro3d/prepare.py` 可从固定上游重新生成适配文件，内部兼容类保存在源码树中。

自制测试资源见 `tests/micro3d/`，不依赖游戏文件。实机测试覆盖固定点三角函数、仿射变换、模型/动作/纹理加载、纹理像素、骨骼平移、排队绘制、图元深度遮挡、命令列表、BMP 透明色、裁剪、同色 2D 覆盖与交错绘制；`tests/midp/Micro3DSmoke.java` 与 `self-test.sh` 提供回归。完整设备日志见 `logs/micro3d-full-regression-device.log`。

《珍宝塔》实机已进入关卡，3D 场景和人物可显示，音乐有输出，Guide 退出后无残留 VM / Micro3D 进程。截图 `logs/micro3d-treasure.png`，日志 `logs/micro3d-treasure-device.log`；测试使用 `/tmp` 下独立存档，未改写用户该游戏存档。其他游戏兼容性和性能仍需逐个验证。

#### 《珍宝塔》性能优化

在相同 240×320 关卡、相同输入脚本下，原版稳定段约 2.87 FPS，优化后约 19.8 FPS，约为原来的 6.9 倍。除渲染调用统计外，`tests/native/frame_sample.c` 独立读取 VM 屏幕帧提交序号，确认实际提交约 19.8 FPS；结果仅代表该测试关卡。统计原始数据为 `logs/micro3d-perf-before.log` / `logs/micro3d-perf-verified.log`，各阶段汇总为 `logs/micro3d-perf-summary.json`。

优化包含：GLES 无返回值命令批量提交，查询仍保留有序同步；使用 memfd 共享内存传递顶点、纹理及读回像素；原生批量转换索引和浮点数组；复用有效纹理 ID 与整屏数组；跳过没有透明多边形的第二遍绘制。连续 3D 绘制不再每个模型都读回整屏，而在实际 2D 绘制、Image.getRGB、区域复制或释放 Graphics 时才同步，因此仍支持同色覆盖和 2D/3D 交错绘制。

性能日志默认关闭，开发测试时可设置 `PHONEME_MICRO3D_PROFILE=1`。独立帧率采样工具可用 AArch64 GCC 编译：`aarch64-none-linux-gnu-gcc -O2 -Iport tests/native/frame_sample.c -o frame-sample`，在掌机运行游戏时执行。新增头文件依赖已显式加入 `micro3d/lib.gmk`，避免旧 MIDP 构建器漏编 native 客户端更新。
