#!/bin/sh
# on the build VM: mame.sh name last_frame [VAR=value ...]    see cap.lua. SET=imolagpo for set 2
n=$1; l=$2; shift 2; cd ~/imolagp; mkdir -p runs; SET=imolagp; E=""
for i in "$@"; do case $i in SET=*) SET=${i#SET=};; *) E="$E -e $i";; esac; done
[ "$SET" = imolagpo ] && E="$E -e OLD=1"
timeout -s KILL ${LIMIT:-600} docker run --rm --cpus 1 --network none -u $(id -u):$(id -g) -e HOME=/tmp -e SDL_VIDEODRIVER=dummy -e SDL_AUDIODRIVER=dummy -e OUT=/w/runs/$n.m.rec -e LAST=$l $E -v $PWD:/w -w /tmp --entrypoint /usr/games/mame mame-trixie \
 $SET -rompath /w/roms -video none -sound none -nothrottle -skip_gameinfo -samplerate 48000 -wavwrite /w/runs/$n.wav -autoboot_delay 0 -autoboot_script /w/core/sim/${LUA:-cap.lua} > runs/$n.m.txt 2>&1
