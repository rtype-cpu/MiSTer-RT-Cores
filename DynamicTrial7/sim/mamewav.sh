#!/bin/bash
# on the VM: sim/mame.sh <name> <frames> [VAR=value ...]; result in out/<name>.mem .pic; ZIP=roms or romsp (patched)
O=$1; F=$2; shift 2; cd ~/dt7; mkdir -p out/nv_$O; R=roms; E=(); for a in "$@"; do case $a in ROMS=*) R=${a#*=};; *) E+=(-e "$a");; esac; done
docker run --rm --name dt7_m_$O --network none --cpus 1 -u $(id -u):$(id -g) -e HOME=/tmp -e OUT=/m/out/$O -e NF=$F "${E[@]}" -v ~/dt7:/m -w /tmp mame-trixie nice /m/mame/nwp dt7 -rompath /m/$R -video none -sound none -nothrottle -skip_gameinfo \
 -nvram_directory /m/out/nv_$O -cfg_directory /tmp -wavwrite /m/out/$O.wav -snapshot_directory /m/out -autoboot_delay 0 -autoboot_script /m/sim/mame.lua 2>&1 | tail -4
