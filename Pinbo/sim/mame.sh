#!/bin/bash
# on the build VM: mame.sh game name frames [script|-] [dsw1] [dsw2]     [WAV=1]
cd ~/pinbo; I=mame-trixie; M=/usr/games/mame; [ -n "$STEP" ] && { I=nwp-mamebuild; M=/w/mame_step; }     # STEP=1: MAME 0.276 with lasso's processors in step (set_perfect_quantum)
mkdir -p out/$2; X=(); [ "${4:--}" != - ] && X=(-e SCRIPT=/w/play/$4); [ -n "$5" ] && X+=(-e DSW1=$5); [ -n "$6" ] && X+=(-e DSW2=$6);
timeout ${LIMIT:-300} docker run --rm --network none --cpus 1 -u $(id -u):$(id -g) -e HOME=/tmp -v $PWD:/w -w /tmp -e FRAMES=$3 -e OUT=/w/out/$2/m "${X[@]}" $I $M $1 -rompath /w/roms -cfg_directory /tmp/c -nvram_directory /tmp/n -video none -sound none -nothrottle -skip_gameinfo -autoboot_delay 0 -autoboot_script /w/core/sim/cap.lua -samplerate 48000 ${WAV:+-wavwrite /w/out/$2/m.wav} > out/$2/m.txt 2>&1
