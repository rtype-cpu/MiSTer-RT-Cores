#!/bin/bash
# mame.sh <name> <pictures> <script|-> <switches> : records MAME 0.276 (or MAMEBIN=file: a changed one) into out/<name>/m.*
cd ~/bowl3d; o=out/$1; mkdir -p $o; e=(-e FRAMES=$2 -e OUT=/w/$o/m -e DSW=${4:-0}); [ "${3:--}" != - ] && e+=(-e SCRIPT=/w/play/$3)
docker run --rm --name bowl3d_m_$1 --network none --cpus 1 -u $(id -u):$(id -g) -e HOME=/tmp -e SDL_VIDEODRIVER=dummy "${e[@]}" -v $PWD:/w -w /tmp --entrypoint nice mame-trixie \
 ${MAMEBIN:-/usr/games/mame} bowl3d -rompath /w/roms -cfg_directory /tmp/c -nvram_directory /tmp/n -video none -sound none -nothrottle -seconds_to_run $(( $2 / 55 + 5 )) -skip_gameinfo -autoboot_delay 0 -autoboot_script /w/core/sim/mame_log.lua > $o/mame.txt 2>&1
wc -l < $o/m.idx
