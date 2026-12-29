#!/bin/sh
# mame.sh set name frames every [inp]
cd ~/thehand_20261226
docker run --rm --user $(id -u) -e HOME=/tmp --cpus 1 -v $PWD:/w -w /w -e OUT=/w/out/$2 -e NF=$3 -e EV=$4 -e INP=/w/sim/$5 -e DIPSET=1 ${NOPIX:+-e NOPIX=1} --entrypoint /usr/games/mame mame-trixie:latest $1 -rompath /w/roms -video none -sound none -nothrottle -skip_gameinfo -cfg_directory /tmp/c -nvram_directory /tmp/n -autoboot_delay 0 -autoboot_script /w/sim/cap.lua 2>&1 | grep -viE "XDG|ALSA"
