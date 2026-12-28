#!/bin/sh
# run_mame.sh <set> <rom folder> <output folder>, settings: see mame_log.lua. DSW: hex. MAME: the program, newer than 0.276
rm -rf "$3"; mkdir -p "$3/cfg"; H=$(cd "$(dirname "$0")" && pwd); D=$((0x$DSW))
{
echo '<?xml version="1.0"?><mameconfig version="10"><system name="'$1'"><input>'
for m in 3:1 12:4 16:0 32:0 64:0 128:0; do echo "<port tag=\":DSW\" type=\"DIPSWITCH\" mask=\"${m%:*}\" defvalue=\"${m#*:}\" value=\"$((D & ${m%:*}))\"/>"; done
echo '</input></system></mameconfig>'
} > "$3/cfg/$1.cfg"
OUT=$3 SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy $MAME $1 -rompath "$2" -video none -sound none -nothrottle -skip_gameinfo \
  -wavwrite "$3/mame.wav" -samplerate 48000 -autoboot_delay 0 -autoboot_script "$H/mame_log.lua" -cfg_directory "$3/cfg" -nvram_directory "$3/nv" > "$3/mame.out" 2>&1
tail -3 "$3/mame.out"
