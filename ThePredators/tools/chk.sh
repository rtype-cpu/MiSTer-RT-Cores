#!/bin/bash
# on the build VM: chk.sh <name> <game seconds> [keys]: every word the 68000 takes against the ROM (build with OBJ=obj13 CHK=1)
cd ~/predators; N=$1; S=$2; shift 2; mkdir -p out/chk_$N
docker run --rm --network none --cpus 1 -u $(id -u):$(id -g) -e HOME=/tmp -v $PWD:/w -w /w/core/sim predators-sim obj13/tb /w/rom/pred.rom /w/out/chk_$N 99999 secs=$S $* > out/chk_$N/result.txt 2>&1; tail -3 out/chk_$N/result.txt
