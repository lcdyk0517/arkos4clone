#!/bin/bash
# ARMSX2 (PS2) launcher for dArkOS 3326, modelled on the 3562 ps2.sh:
# per-card data root on the SD card, key INI fields repaired on every start
# because ARMSX2 rewrites them on an abnormal exit.
ROM="${1:-}"

DATA=/roms/ps2/armsx2
APP=/opt/armsx2/bin/armsx2-sdl
[ -x "$APP" ] || { echo "PS2: missing $APP"; sleep 5; exit 1; }

# Ensure zram swap is up before the emulator (the 3326 has 1 GB RAM).
# ArkOS normally sets it up at boot from /etc/zram.conf; krkr2's launcher
# re-checks it, and so do we, falling back to a 512M lz4 zram.
ensure_zram() {
  grep -q -E "zram0|swapfile" /proc/swaps 2>/dev/null && return 0
  if [ -x /usr/local/bin/zram-setup.sh ]; then
    sudo /usr/local/bin/zram-setup.sh start >/dev/null 2>&1 || true
  fi
  if ! grep -q zram0 /proc/swaps 2>/dev/null && sudo modprobe zram 2>/dev/null; then
    echo lz4 | sudo tee /sys/block/zram0/comp_algorithm >/dev/null 2>&1 || true
    echo 512M | sudo tee /sys/block/zram0/disksize >/dev/null 2>&1 || true
    sudo mkswap /dev/zram0 >/dev/null 2>&1
    sudo swapon /dev/zram0 -p 100 2>/dev/null || true
  fi
}
ensure_zram

mkdir -p "$DATA"/{memcards,sstates,snaps,cache,textures,cheats,patches,logs,inputprofiles} \
         "$DATA/.config/ARMSX2/inis" "$DATA/.local/share"

# First start on a fresh card: take the previous ~/.config/ARMSX2 (BIOS,
# memory cards, settings) with us.
if [ -d /home/ark/.config/ARMSX2 ] && [ ! -f "$DATA/.config/ARMSX2/inis/PCSX2.ini" ]; then
  cp -a /home/ark/.config/ARMSX2/. "$DATA/.config/ARMSX2/" 2>/dev/null
fi

INI="$DATA/.config/ARMSX2/inis/PCSX2.ini"

# ARMSX2's DataRoot is $XDG_CONFIG_HOME/ARMSX2, so point HOME at the card.
export HOME="$DATA"
export XDG_CONFIG_HOME="$DATA/.config"
export XDG_DATA_HOME="$DATA/.local/share"

# Vulkan works on 4.4 as well (malisx2 falls back to its 11.7 atom layout), so
# both kernels launch the same way.
#
# A PS2 BIOS is 4-8 MB; a PS1 one (512K) next to it is skipped by ARMSX2 itself.
BIOS_DIR=""
for d in /roms/bios /roms/ps2/bios /roms2/bios "$DATA/.config/ARMSX2/bios" /home/ark/.config/ARMSX2/bios; do
  [ -d "$d" ] || continue
  if [ -n "$(find "$d" -maxdepth 1 -iname 'SCPH*.BIN' -size +3M 2>/dev/null | head -1)" ]; then
    BIOS_DIR="$d"
    break
  fi
done

# Key settings: Renderer 14 (Vulkan). Auto (-1) is what makes it exit before the
# GS comes up, i.e. the "flash quit". OpenPauseMenu (FN, or Select+X) and
# QuitApplication (Start+Select) are written
# here because ARMSX2 restores its keyboard defaults on exit.
TEMPLATE=/opt/armsx2/PCSX2.ini.template
if [ ! -f "$INI" ] || ! grep -q '^SettingsVersion' "$INI" 2>/dev/null; then
  cp -f "$TEMPLATE" "$INI"
fi

put_ini() {
  section=$1 key=$2 value=$3
  if grep -q "^$key[[:space:]]*=" "$INI"; then
    sed -i -E "s|^$key[[:space:]]*=.*|$key = $value|" "$INI"
  elif grep -q "^\[$section\]" "$INI"; then
    awk -v s="[$section]" -v l="$key = $value" '{ print } $0 == s { print l }' "$INI" > "$INI.tmp" && mv "$INI.tmp" "$INI"
  else
    printf '\n[%s]\n%s = %s\n' "$section" "$key" "$value" >> "$INI"
  fi
}

# The speed settings for the RK3326. The template has them already; this brings
# an INI from an older version up to date, once, so a setting the player changes
# afterwards stays changed. Raise PROFILE when the list changes.
PROFILE=2
apply_performance() {
  [ "$(cat "$DATA/.speed-profile" 2>/dev/null)" = "$PROFILE" ] && return
  put_ini EmuCore/GS upscale_multiplier 1
  put_ini EmuCore/GS VsyncEnable false
  put_ini EmuCore/GS PrecompilePipelines true
  put_ini EmuCore/GS SkipDuplicateFrames true
  put_ini EmuCore/GS texture_preloading 2
  # Splitting the graphics thread only costs time on four cores. The VU1 and IOP
  # threads are left to ARMSX2, which turns them on where they help.
  put_ini EmuCore/GS GSSplitChoice 2
  put_ini EmuCore/Speedhacks VU1ThreadChoice 0
  put_ini EmuCore/Speedhacks IOPThreadChoice 0
  # Keep the IOP thread close to the EE. With ARMSX2's own value, a whole frame,
  # Metal Slug Anthology hangs before its menu. The mark keeps ARMSX2 from
  # taking this value for its old default and raising it.
  put_ini EmuCore/Speedhacks iopThreadLag 24576
  put_ini UI IopThreadLagMigrated true
  put_ini EmuCore/Speedhacks EECycleRate 0
  put_ini EmuCore/Speedhacks fastCDVD true
  put_ini EmuCore/Speedhacks WaitLoop true
  put_ini EmuCore/Speedhacks IntcStat true
  echo "$PROFILE" > "$DATA/.speed-profile"
}

repair_ini() {
  [ -f "$INI" ] || return 1
  grep -q '^SettingsVersion' "$INI" || return 1
  put_ini EmuCore/GS Renderer 14
  [ -n "$BIOS_DIR" ] && sed -i "s|^Bios = .*|Bios = $BIOS_DIR|" "$INI"
  apply_performance
  # Button names in the menus as printed on the console: B below, A on the right.
  grep -q '^FullscreenUIGlyphStyle' "$INI" || put_ini UI FullscreenUIGlyphStyle nintendo
  sed -i -E '/^(OpenPauseMenu|QuitApplication)[[:space:]]*=/d' "$INI"
  if grep -q '^\[Hotkeys\]' "$INI"; then
    awk -v a="OpenPauseMenu = SDL-0/Guide" \
        -v b="OpenPauseMenu = SDL-0/Back & SDL-0/FaceNorth" \
        -v c="QuitApplication = SDL-0/Start & SDL-0/Back" \
        '{ print } /^\[Hotkeys\]/{ print a; print b; print c }' "$INI" > "$INI.tmp" && mv "$INI.tmp" "$INI"
  else
    printf '\n[Hotkeys]\nOpenPauseMenu = SDL-0/Guide\nOpenPauseMenu = SDL-0/Back & SDL-0/FaceNorth\nQuitApplication = SDL-0/Start & SDL-0/Back\n' >> "$INI"
  fi
}

if ! repair_ini; then
  cp -f "$TEMPLATE" "$INI"
  repair_ini || true
fi

# A single-track .cue defeats ARMSX2's CDVD open; use the .bin it names.
case "${ROM##*.}" in
  cue|CUE)
    _bn=$(sed -n 's/^FILE "\(.*\)" BINARY.*/\1/p' "$ROM" 2>/dev/null | head -1)
    if [ -n "$_bn" ] && [ "$(grep -c '^[[:space:]]*TRACK' "$ROM" 2>/dev/null)" = "1" ] \
       && [ -f "$(dirname "$ROM")/$_bn" ]; then
      ROM="$(dirname "$ROM")/$_bn"
    fi
    ;;
esac

export SDL_VIDEODRIVER=kmsdrm
export SDL_AUDIODRIVER=alsa
export VK_ICD_FILENAMES=/opt/malisx2/malisx2.json
# malisx2 presents by itself. The Vulkan WSI layer brings no speed here and cannot
# create a swapchain on 4.4, which has no DMA-BUF heap.
export DISABLE_WSI_LAYER=1
# By position, as on a PS2 pad: B is Cross, A is Circle, X is Triangle, Y is
# Square. FN is the guide button.
export SDL_GAMECONTROLLERCONFIG="190000004b4800000011000000010000,GO-Super Gamepad,x:b3,a:b0,b:b1,y:b2,back:b12,start:b13,dpleft:b10,dpdown:b9,dpright:b11,dpup:b8,leftshoulder:b4,lefttrigger:b6,rightshoulder:b5,righttrigger:b7,leftstick:b14,rightstick:b15,guide:b16,leftx:a0,lefty:a1,rightx:a2,righty:a3,platform:Linux,"

# Follow the ES language, as kodi.sh does: zh-CN switches ARMSX2's UI too.
if grep -q '<string name="Language" value="zh-CN" />' \
      /home/ark/.emulationstation/es_settings.cfg 2>/dev/null; then
	export ARMSX2_LANGUAGE=zh-CN
fi

LOG="$DATA/logs/last_run.log"
# ArkOS 2.30 cannot load a trixie binary directly: start it through the bundled
# glibc runtime, as dolphin.sh does. dArkOS4Clone runs a current glibc (2.41),
# so there the binary starts natively.
# The explicit loader leaves /proc/self/exe pointing at ld.so, which breaks
# ARMSX2's AppRoot lookup; use the binary whose interpreter is the bundled
# runtime instead. dArkOS4Clone's glibc is current enough for the native one.
if [ -x /opt/glibc-2.42/64/lib/ld-linux-aarch64.so.1 ] && [ -x "$APP.glibc242" ]; then
	LD_LIBRARY_PATH="/opt/armsx2/lib:/opt/glibc-2.42/64/lib:/usr/lib/aarch64-linux-gnu:/lib/aarch64-linux-gnu" \
		"$APP.glibc242" ${ROM:+"$ROM"} > "$LOG" 2>&1
	RC=$?
else
	LD_LIBRARY_PATH="/opt/armsx2/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" \
		"$APP" ${ROM:+"$ROM"} > "$LOG" 2>&1
	RC=$?
fi

# Started by hand with ES stopped: bring the UI back instead of leaving tty1.
if ! systemctl is-active --quiet emulationstation; then
  sudo systemctl start emulationstation
fi
sync
exit $RC
