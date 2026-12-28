#!/bin/bash
# mcap.sh <game> <name> <frames> [VAR=value ...]   MAME capture on the build VM
cd ~/rotaryfighter; g=$1 o=$2 n=$3; shift 3; e=(); for v in "$@"; do e+=(-e "$v"); done; mkdir -p cap
docker run --rm --cpus 1 --name rf_$o -u $(id -u) -e SDL_VIDEODRIVER=dummy -e HOME=/tmp -e OUT=/w/cap/$o.bin -e FRAMES=$n "${e[@]}" -v $PWD:/w -w /w --entrypoint /usr/games/mame mame-trixie $g -rompath /w/roms -video none -sound none -nothrottle -skip_gameinfo -nvram_directory /tmp -cfg_directory /tmp/$o -autoboot_script /w/sim/cap.lua -autoboot_delay 0 2>&1 | grep -v -i "alsa\|average\|sample"
ls -l cap/$o.bin
