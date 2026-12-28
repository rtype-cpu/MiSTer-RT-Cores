#!/bin/sh
# mame.sh script out frames [dsw] [skip]
cd ~/supertank; docker run --rm -u $(id -u) -e HOME=/tmp -v $PWD:/work -w /tmp -e SCRIPT=/work/sim/$1 -e OUT=/work/sim/out/$2 -e FRAMES=$3 -e DSW=$4 -e SKIP=${5:-0} mame-trixie /usr/games/mame supertnk -rompath /work/mroms -video none -sound none -nothrottle -skip_gameinfo -autoboot_delay 0 -autoboot_script /work/sim/mame.lua -wavwrite /work/sim/out/$2.wav -nonvram_save
