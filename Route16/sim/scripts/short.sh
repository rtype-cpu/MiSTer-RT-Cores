#!/bin/bash
# job: ~/route16 with core, roms, scripts
cd /w; mkdir -p so logs
P=${1:-3}
{
echo "== sync changes"; mkdir -p sc; (cd sc; verilator --cc --exe --build -O3 -Wno-fatal --top-module video -Mdir o -o t ../core/rtl/video.sv ../core/sim/sync_change.cpp > sc.log 2>&1 || tail -5 sc.log; o/t 3000)
core/sim/build.sh 8 $PWD/roms/route16.bin > logs/b8 2>&1 || tail -5 logs/b8
run() { D=8 MCU=1 BOARD=1 core/sim/run.sh "$@" > logs/$(basename $2) 2>&1; echo "$2 $?"; }
for x in "route16 T_route16 0 0" "route16 T_route16 1 0" "route16 T_route16 2 0" "route16 T_route16 2p 100" "speakres T_speakres 0 0" "speakres T_speakres 2 0" "speakres T_speakres 1p 100"; do set -- $x; echo $x; done > list
export -f run; xargs -P $P -L 1 bash -c 'run $0 so/S_$0_$2 900 every=10 pixevery=20 shorter=${2%p} pauses=$3 script=scripts/$1.txt' < list
cat logs/S_*
for g in route16 speakres; do for m in 1 2 1p 2p; do [ -d so/S_${g}_$m ] && for f in run.ram run.pix writes.log; do cmp so/S_${g}_0/$f so/S_${g}_$m/$f && echo "$g $m $f same"; done; done; done
ls -la so/S_route16_0
} > logs/short.txt 2>&1
