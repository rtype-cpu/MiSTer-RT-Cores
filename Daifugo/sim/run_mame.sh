#!/bin/sh
# run_mame.sh <rom folder> <output folder>, settings: see mame_log.lua. DSW: hex. MAME: the program
rm -rf "$2"; mkdir -p "$2/cfg"; H=$(cd "$(dirname "$0")" && pwd); D=$((0x$DSW))
{
echo '<?xml version="1.0"?><mameconfig version="10"><system name="daifugo"><input>'
for m in 3:0 4:0 8:8 16:16 32:32 64:64 128:128; do echo "<port tag=\":DSW\" type=\"DIPSWITCH\" mask=\"${m%:*}\" defvalue=\"${m#*:}\" value=\"$((D & ${m%:*}))\"/>"; done
echo '</input></system></mameconfig>'
} > "$2/cfg/daifugo.cfg"
OUT=$2 SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy $MAME daifugo -rompath "$1" -video none -sound none -nothrottle -skip_gameinfo \
  -wavwrite "$2/mame.wav" -samplerate 48000 -autoboot_delay 0 -autoboot_script "$H/mame_log.lua" -cfg_directory "$2/cfg" -nvram_directory "$2/nv" > "$2/mame.out" 2>&1
tail -3 "$2/mame.out"
