#!/bin/sh
# in the MAME container: mame.sh name frames [script]; other settings from the environment
d=/w/out/$1; mkdir -p $d; [ -n "$3" ] && export SCRIPT=/w/sim/play/$3
FRAMES=$2 OUT=$d/m /usr/games/mame ${SET:-galaxygn} -rompath /w/zips -cfg_directory /tmp/c -nvram_directory /tmp/n -video none -sound none -nothrottle -skip_gameinfo -autoboot_delay 0 -autoboot_script /w/sim/mame.lua -samplerate 48000 -wavwrite $d/m.wav $MAMEARGS > $d/m.txt 2>&1
