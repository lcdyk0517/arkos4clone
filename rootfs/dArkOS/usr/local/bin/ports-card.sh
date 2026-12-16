#!/bin/bash
# PortMaster's control.txt looks for "roms2" in /etc/fstab to pick the card for
# all ports, so with ports on both cards only those on SD2 would start.
#
#   ports-card.sh <port script>   before a port: point fstab at the port's card
#   ports-card.sh                 after it: back to what the SD card mode wants

MARKER='^[[:space:]]*#[[:space:]]*roms2[[:space:]]*$'

case "$1" in
  /roms2/*) want=1 ;;
  /roms/*)  want=0 ;;
  *)        grep -q '<path>/roms2/' /etc/emulationstation/es_systems.cfg && want=1 || want=0 ;;
esac

grep -q "$MARKER" /etc/fstab && have=1 || have=0

if (( want && ! have )); then
  # $a also ends a last line that lacks its newline
  sudo sed -i '$a # roms2' /etc/fstab
elif (( ! want && have )); then
  sudo sed -i "/$MARKER/d" /etc/fstab
fi
