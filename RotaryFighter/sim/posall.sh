#!/bin/bash
# posall.sh: every CRT Position and Shorter Picture: place and length of picture and sync, 256 and 240 line games
cd ~/rotaryfighter; mkdir -p res; docker run --rm --cpus 2 -e EXE=pos -u $(id -u) -v $PWD:/w -w /w --entrypoint sim/mkpz.sh jtsim-flip2 || exit 1
for g in 0 2; do docker run --rm --cpus 1 -u $(id -u) -v $PWD:/w -w /w --entrypoint sim/objp/pos jtsim-flip2 rom/img$g.bin $g > res/pos$g.txt & done; wait; cat res/pos*.txt
