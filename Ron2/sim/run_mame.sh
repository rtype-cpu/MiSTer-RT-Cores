#!/bin/sh
# run_mame.sh <set> <output folder>, inside the container. env: see mame_log.lua; DIP="port:mask:value ..." (hex, value as in MAME)
O=/w/$2; rm -rf $O; mkdir -p $O/cfg; H=/w/core/sim
{ echo '<?xml version="1.0"?><mameconfig version="10"><system name="'$1'"><input>'
for d in $DIP; do IFS=: read p m v <<X
$d
X
echo "<port tag=\":$p\" type=\"DIPSWITCH\" mask=\"$((0x$m))\" defvalue=\"$((0x$m))\" value=\"$((0x$v))\"/>"; done
echo '</input></system></mameconfig>'; } > $O/cfg/$1.cfg
OUT=$O SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy timeout ${LIM:-600} /w/mame/nwp $1 -rompath /w/roms -video none -sound none -nothrottle -skip_gameinfo \
 -wavwrite $O/mame.wav -samplerate 48000 -autoboot_delay 0 -autoboot_script $H/mame_log.lua -cfg_directory $O/cfg -nvram_directory $O/nv > $O/mame.out 2>&1
tail -2 $O/mame.out
