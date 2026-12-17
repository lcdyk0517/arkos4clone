#!/bin/bash

# ==================== 日志配置 ====================
LOG_FILE="/boot/boot.log"

# 初始化日志（追加模式）
log() {
  local ts; ts="$(date '+%Y-%m-%d %H:%M:%S')"
  echo "[$ts] $*" | tee -a "$LOG_FILE"
}

log "========== expandtoexfat.sh Start =========="

# Disk holding the root filesystem: mmcblk0 on SD, mmcblk2 on eMMC
DISK=/dev/$(lsblk -no PKNAME "$(findmnt -no SOURCE /)")

# ==================== Step 1: 卸载 roms ====================
log "=== Step 1: Unmount /roms ==="
# 开机时并行启动的服务可能仍占用 /roms 或 p3: 此时卸载失败, 内核拒绝移除 p3
# ("Device or resource busy"), mkfs.exfat 也随之失败, 只能重启重试。
# 最多等待 20 秒让 p3 释放, 若仍被占用则记录占用者。
for i in $(seq 1 20); do
  if mountpoint -q /roms; then
    sudo umount /roms 2>/dev/null && log "Unmounted /roms"
  fi
  if ! mountpoint -q /roms && ! sudo fuser -s ${DISK}p3 2>/dev/null; then
    break
  fi
  if [ "$i" -eq 1 ]; then
    log "/roms or ${DISK}p3 is busy, waiting for it to be released. Holders:"
    sudo fuser -vm /roms ${DISK}p3 2>&1 | tee -a "$LOG_FILE"
  fi
  sleep 1
done
if mountpoint -q /roms || sudo fuser -s ${DISK}p3 2>/dev/null; then
  log "WARNING: /roms or ${DISK}p3 still busy after 20s"
else
  log "/roms is unmounted and ${DISK}p3 is free"
fi

#sudo ln -s /dev/mmcblk0 /dev/hda
#sudo ln -s /dev/mmcblk0p3 /dev/hda3

sudo chmod 666 /dev/tty1
export TERM=linux
height="15"
width="55"

# The DTB of the console in use is the one that the boot menu names: the DTBs
# of every console are in the boot partition, so a file alone does not tell
# the device.
dtb=$(/usr/local/bin/bootconf get /boot dtb 2>/dev/null)
case ${dtb##*/} in
  rk3326-rg351v-*|rk3326-rg351mp-linux.dtb|rk3326-gameforce-linux.dtb|rk3326-odroidgo3-linux.dtb|rk3566.dtb|rk3566-OC.dtb)
    log "Detected RK3326/RK3566 device, setting larger font"
    sudo setfont /usr/share/consolefonts/Lat7-Terminus20x10.psf.gz
    height="20"
    width="60" ;;
esac

# ==================== Step 2: 首次分区扩展 ====================
# p2 构建时已扩到 11G，首启不再扩容 p2，仅把 p3 扩到盘尾
log "=== Step 2: Check partition expansion status ==="
if [ ! -f /boot/doneit ]; then
  log "First run: expanding partition 3"
  sudo echo ", +" | sudo sfdisk -N 3 --force $DISK 2>&1 | tee -a "$LOG_FILE"
  sudo touch "/boot/doneit"
  log "Created /boot/doneit marker"
  dialog --infobox "EASYROMS partition expansion and conversion to exfat in process.  The device will now reboot to continue the process..." $height $width 2>&1 > /dev/tty1
  sleep 5
  log "Rebooting for partition expansion..."
  sudo reboot
fi
log "Partition already expanded (doneit exists)"

# ==================== Step 3: 重建 p3 (原厂流程；p2 已是 11G 不再扩容) ====================
log "=== Step 3: Recreate partition 3 ==="
printf "d\n3\nw\n" | sudo fdisk $DISK 2>&1 | tee -a "$LOG_FILE"

ext4endSector=$(sudo sfdisk -l $DISK | grep "${DISK}p2" | awk '{print $3}')
exfatstartSector=$(echo print 1+$ext4endSector | perl)
log "Creating new partition 3 starting at sector $exfatstartSector..."
printf "n\np\n3\n$exfatstartSector\n\nt\n3\n11\nw\n" | sudo fdisk $DISK 2>&1 | tee -a "$LOG_FILE"

# ==================== Step 4: 格式化 exFAT ====================
log "=== Step 4: Format exFAT partition ==="
log "Creating exFAT filesystem on ${DISK}p3..."
sudo mkfs.exfat -s 16K -n EASYROMS ${DISK}p3 2>&1 | tee -a "$LOG_FILE"
sync
sleep 2

log "Running fsck on exFAT partition..."
sudo fsck.exfat -a ${DISK}p3 2>&1 | tee -a "$LOG_FILE"
sync

log "Setting partition type to exFAT (07)..."
printf "t\n3\n7\nw\n" | sudo fdisk $DISK 2>&1 | tee -a "$LOG_FILE"

# ==================== Step 5: 挂载 roms ====================
log "=== Step 5: Mount /roms ==="
sudo mount -t exfat -w ${DISK}p3 /roms 2>&1 | tee -a "$LOG_FILE"
exitcode=$?
log "Mount exit code: $exitcode"
sleep 2

# ==================== Step 6: 解压 roms.tar ====================
log "=== Step 6: Extract roms.tar ==="
if [ -f /roms.tar ]; then
  log "Extracting /roms.tar to / ..."
  # --no-same-owner/--no-same-permissions: exFAT 不支持 chown/chmod，
  # 不加的话每个文件都会报 Operation not permitted；属主由挂载参数 (fstab uid/gid) 决定
  sudo tar --warning=no-timestamp --no-same-permissions --no-same-owner -xvf /roms.tar -C / 2>&1 | tee -a "$LOG_FILE"
  rc=${PIPESTATUS[0]}
  if [ "$rc" -eq 0 ]; then
    log "roms.tar extraction completed"
  else
    log "WARNING: roms.tar extraction FAILED (tar exit $rc) - archive may be truncated/corrupt"
  fi
else
  log "WARNING: /roms.tar not found!"
fi
sync
sleep 2

# ==================== Step 7: 配置 fstab ====================
log "=== Step 7: Configure fstab ==="
if [ -f /boot/fstab.exfat ]; then
  sudo cp /boot/fstab.exfat /etc/fstab
  log "Copied /boot/fstab.exfat to /etc/fstab"
else
  log "WARNING: /boot/fstab.exfat not found"
fi
sync

sudo rm -f /boot/doneit*
log "Removed /boot/doneit marker"

# 删除 roms.tar (非特定设备; 解包失败则保留供诊断与手动重试)
case ${dtb##*/} in
  rk3326-rg351v-*|rk3326-rg351mp-linux.dtb) ;;
  *)
    if [ "$rc" -eq 0 ]; then
      sudo rm -f /roms.tar
      log "Removed /roms.tar"
    else
      log "Keeping /roms.tar (extraction failed) - manual retry: sudo tar -xf /roms.tar -C /"
    fi ;;
esac

sudo rm -f /boot/fstab.exfat
log "Removed /boot/fstab.exfat"

# ==================== Step 8: 调用 clone.sh ====================
log "=== Step 8: Run clone.sh ==="
if [ $exitcode -eq 0 ]; then
  dialog --infobox "The expansion of the EASYROMS partition and conversion to exFAT have been completed. The system will now enter ArkOS Clone adjustment." $height $width 2>&1 > /dev/tty1 | sleep 3
  
  log "Running /boot/clone.sh..."
  /boot/clone.sh 2>&1 | tee -a "$LOG_FILE" || log "clone.sh exited with error (ignored)"
  
  # systemctl disable firstboot.service
  # sudo rm -v /boot/firstboot.sh
  
  log "Copying clone.sh to firstboot.sh..."
  sudo cp /boot/clone.sh /boot/firstboot.sh
  sudo rm /boot/clone.sh
  sudo rm -v -- "$0" 2>&1 | tee -a "$LOG_FILE"
  
  log "========== expandtoexfat.sh Complete =========="
  
  dialog --colors --infobox \
  "Clone adjustment completed. The system will now reboot.  

  \Z1\ZbNote:\Zn On the first boot, PortMaster will install some dependencies. This may take a few minutes, so please be patient." \
  $height $width 2>&1 > /dev/tty1 | sleep 10
  
  reboot
else
  dialog --infobox "EASYROMS partition expansion and conversion to exfat failed for an unknown reason.  Please expand the partition using an alternative tool such as Minitool Partition Wizard.  System will reboot and load ArkOS now." $height $width 2>&1 > /dev/tty1 | sleep 10
  
  log "ERROR: Mount failed with exit code $exitcode"
  log "Running /boot/clone.sh anyway..."
  /boot/clone.sh 2>&1 | tee -a "$LOG_FILE" || log "clone.sh exited with error (ignored)"
  
  # systemctl disable firstboot.service
  # sudo rm -v /boot/firstboot.sh
  
  sudo cp /boot/clone.sh /boot/firstboot.sh
  sudo rm /boot/clone.sh
  sudo rm -v -- "$0" 2>&1 | tee -a "$LOG_FILE"
  
  log "========== expandtoexfat.sh Failed (mount error) =========="
  sleep 3
  reboot
fi
