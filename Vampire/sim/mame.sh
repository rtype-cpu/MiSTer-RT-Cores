#!/bin/bash
# on the build VM: mame.sh name last_frame [VAR=value ...]     settings: see cap.lua
n=$1; l=$2; shift 2; E=(-e OUT=/w/runs/m_$n -e LAST=$l); for i in "$@"; do E+=(-e "$i"); done
cd ~/vampire; rm -rf runs/m_$n; mkdir -p runs/m_$n
docker run --rm --name vampire_m_$n --cpus 1 --network none -u $(id -u):$(id -g) -e HOME=/tmp -e SDL_VIDEODRIVER=dummy -e SDL_AUDIODRIVER=dummy "${E[@]}" -v $PWD:/w -w /tmp mame-trixie:latest \
 /usr/games/mame vampire -rompath /w/roms -video none -sound none -nothrottle -skip_gameinfo -autoboot_delay 0 -autoboot_script /w/core/sim/cap.lua -samplerate 48000 -wavwrite /w/runs/m_$n/mame.wav > runs/m_$n/mame.out 2>&1
tail -2 runs/m_$n/mame.out
