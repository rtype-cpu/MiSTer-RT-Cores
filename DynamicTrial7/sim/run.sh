#!/bin/bash
# on the VM in ~/dt7:  sim/run.sh <name> <frames> [key=value ...]   OBJ=obj0 without sound, ROM=rom.bin
O=$1; F=$2; shift 2; mkdir -p ~/dt7/out
docker run --rm --name dt7_r_${O}_$$_$RANDOM --network none --cpus 1 -u $(id -u):$(id -g) -v ~/dt7:/w -w /w/sim ${IMG:-jtsim-flip2} nice timeout ${TMO:-7000} ${OBJ:-obj}/tb /w/roms/${ROM:-rom.bin} /w/out/$O $F "$@" 2>&1 | tee ~/dt7/out/$O.txt
