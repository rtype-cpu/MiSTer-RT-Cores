#!/bin/sh
# run_mame.sh <rom folder> <output folder>, in the container of MAME. D1, D2: switches in hex, the rest see mame_log.lua
rm -rf "$2"; mkdir -p "$2/cfg"; H=$(cd "$(dirname "$0")" && pwd)
sw() { echo "<port tag=\":$1\" type=\"DIPSWITCH\" mask=\"$2\" defvalue=\"$2\" value=\"$(($3 & $2))\"/>"; }
{
echo '<?xml version="1.0"?><mameconfig version="10"><system name="josvolly"><input>'
for m in 1 2 12 48 64 128; do sw DSW1 $m 0x${D1:-ff}; sw DSW2 $m 0x${D2:-ff}; done
echo '</input></system></mameconfig>'
} > "$2/cfg/josvolly.cfg"
OUT=$2 SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy /usr/games/mame josvolly -rompath "$1" -video none -sound none -nothrottle -skip_gameinfo \
  -wavwrite "$2/mame.wav" -samplerate 48000 -autoboot_delay 0 -autoboot_script "$H/mame_log.lua" -cfg_directory "$2/cfg" -nvram_directory /tmp/nv > "$2/mame.out" 2>&1
tail -1 "$2/mame.out"
