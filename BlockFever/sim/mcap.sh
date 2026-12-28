#!/bin/bash
# mcap.sh <out> <frames> [VAR=value ...]   MAME capture, on the build VM in ~/blockfever
cd ~/blockfever; o=$1 n=$2; shift 2; e=(); for v in "$@"; do e+=(-e "$v"); done; mkdir -p cap snap/$o
docker run --rm --cpus 1 --name bf_$o -u $(id -u) -e SDL_VIDEODRIVER=dummy -e HOME=/tmp -e OUT=/w/cap/$o.bin -e FRAMES=$n "${e[@]}" -v $PWD:/w -w /w --entrypoint /usr/games/mame blockfever-mame blockfvr -rompath /w/roms -video none -sound none -nothrottle -skip_gameinfo -nvram_directory /tmp -cfg_directory /tmp/$o -snapshot_directory /w/snap/$o -autoboot_script /w/sim/cap.lua -autoboot_delay 0 2>&1 | grep -v -i "alsa\|average"
ls -l cap/$o.bin
