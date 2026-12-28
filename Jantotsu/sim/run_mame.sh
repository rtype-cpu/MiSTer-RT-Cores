#!/bin/sh
# run_mame.sh <set> <rom folder> <output folder>, settings: see mame_log.lua. DSW: switches 1 and 2, hex
rm -rf "$3"; mkdir -p "$3/cfg"; H=$(cd "$(dirname "$0")" && pwd)
D1=$((0x$(echo $DSW | cut -c1-2))); D2=$((0x$(echo $DSW | cut -c3-4)))
{
echo '<?xml version="1.0"?><mameconfig version="10"><system name="'$1'"><input>'
for m in 1:0 2:0 28:16 224:128; do echo "<port tag=\":DSW1\" type=\"DIPSWITCH\" mask=\"${m%:*}\" defvalue=\"${m#*:}\" value=\"$((D1 & ${m%:*}))\"/>"; done
for m in 7:7 8:0 16:0 32:0 192:64; do echo "<port tag=\":DSW2\" type=\"DIPSWITCH\" mask=\"${m%:*}\" defvalue=\"${m#*:}\" value=\"$((D2 & ${m%:*}))\"/>"; done
echo '</input></system></mameconfig>'
} > "$3/cfg/$1.cfg"
OUT=$3 SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy /usr/games/mame $1 -rompath "$2" -video none -sound none -nothrottle -skip_gameinfo \
  -wavwrite "$3/mame.wav" -samplerate 48000 -autoboot_delay 0 -autoboot_script "$H/mame_log.lua" -cfg_directory "$3/cfg" -nvram_directory "$3/nv" > "$3/mame.out" 2>&1
tail -3 "$3/mame.out"
