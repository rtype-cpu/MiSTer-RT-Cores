#!/bin/bash
# in a job, next to the folders core and roms: resets.sh : builds the reset test and runs 4 x 15 resets
D="docker run --rm --init --network none -u $(id -u):$(id -g) -v $PWD:/w -w /w -e HOME=/tmp"
[ -f core/sim/obj/cpu/T80pa.v ] || $D --entrypoint sh jtsim-flip2 -c core/sim/make_cpu.sh > /dev/null 2>&1
$D -e QUICK=1 -e OBJ=obj_rst -e TB=resets.cpp --entrypoint sh jtsim-flip2 core/sim/build.sh board roms/rom.bin
mkdir -p out
for s in ${S:-1 2 3 4}; do $D --cpus 1 --entrypoint core/sim/obj_rst/tb jtsim-flip2 roms/rom.bin ${N:-15} $s $((s * 4)) > out/r$s.txt 2>&1 & done; wait; tail -n 1 out/r*.txt
