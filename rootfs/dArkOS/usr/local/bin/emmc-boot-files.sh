#!/bin/bash
# Build the boot files of an eMMC system from /boot/consoles, as selected in emmc.conf.
# Used by "Install to eMMC" and after an OTA update. Usage: emmc-boot-files.sh [boot dir]
set -e
B=${1:-/boot}
C="$B/consoles"
CONF=/usr/local/bin/bootconf
V44=4.4.189
V510=5.10.252
. "$B/emmc.conf"
[ "$KERNEL" = 5.10 ] && KERNEL=$V510   # written before the folder of the kernel was named after its release

case "$KERNEL" in
  original|arkos4clone_fix|arkos4clone_fixed)
    if [ -f "$C/kernel/$V44/Image" ]; then
      KERNEL=$V44
    fi ;;
esac

# The DTBs are in consoles/dtb/<release>/ with overlays in the dtbo folder in
# each. A card written before the layout changed has consoles/dtb/<console>/
# with the DTB of the 5.10 kernel in its 5.10 folder, and the overlays in
# consoles/dtb/dtbo/.
v=$V44; [ "$KERNEL" = $V510 ] && v=$V510
if [ -d "$C/dtb/$V510" ]; then
  dtb="$C/dtb/$v/rk3326-$CONSOLE-linux.dtb"
  [ -f "$dtb" ] || dtb=$(ls "$C/dtb/$v/$CONSOLE/"*.dtb)
  OV=/consoles/dtb/$v/dtbo/rk3326-oc-voltage.dtbo
  emmc_dtbo=$C/dtb/$V44/dtbo/rk3326-emmc.dtbo
else
  k=; [ "$KERNEL" = $V510 ] && k=5.10/
  dtb=$(ls "$C/dtb/$CONSOLE/$k"*.dtb)
  OV=/consoles/dtb/dtbo/${k}rk3326-oc-voltage.dtbo
  emmc_dtbo=$C/dtb/dtbo/rk3326-emmc.dtbo
fi
# extlinux/extlinux.conf as the console ships it, for the eMMC: mmcblk2, with
# the overclock and the voltage overlay, and the DTB with the eMMC overlay
[ -f "$C/conf/$CONSOLE/extlinux.conf" ] || { echo "No extlinux.conf for console $CONSOLE" >&2; exit 1; }
mkdir -p "$B/extlinux" && cp "$C/conf/$CONSOLE/extlinux.conf" "$B/extlinux/"
args=(fdt=/$(basename "$dtb"))
[ -n "$OC" ] && args+=(oc="$OC")
[ -n "$VOLTAGE" ] && args+=(overlay=$OV)
$CONF fix "$B" root=mmcblk2 "${args[@]}"
fdtoverlay -i "$dtb" -o "$B/$(basename "$dtb")" "$emmc_dtbo"
cp "$C/kernel/$KERNEL/Image" "$B/Image"
