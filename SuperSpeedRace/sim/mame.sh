#!/bin/sh
# on the build VM: mame.sh <name> <frames> [script]; FIRST EVERY PIX WAV from the environment
d=~/superspeedrace/mame/$1; rm -rf $d; mkdir -p $d
[ -n "$WAV" ] && W="-wavwrite /w/mame/$1/m.wav"
docker run --rm --cpus 1 -u $(id -u):$(id -g) -e HOME=/tmp -e LAST=$2 -e FIRST -e EVERY -e PIX -e OUT=/w/mame/$1 ${3:+-e SCRIPT=/w/core/sim/scripts/$3} -v ~/superspeedrace:/w -w /w --entrypoint /usr/games/mame mame-trixie sspeedr -rompath /w/roms -video none -sound none -nothrottle -skip_gameinfo -samplerate 48000 $W -autoboot_delay 0 -autoboot_script /w/core/sim/cap.lua -nvram_directory /tmp/n -cfg_directory /tmp/c > $d/out.txt 2>&1
tail -3 $d/out.txt
