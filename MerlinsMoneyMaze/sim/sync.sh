#!/bin/bash
# sync.sh : on the build VM, every H and V position: line, sync and picture lengths in dots
mkdir -p out/sync; docker run --rm --network none --cpus 1 -u $(id -u):$(id -g) -v $PWD:/w -w /w --entrypoint bash jtsim-flip2 -c 'for t in $(seq 0 15); do for a in "hadj=$t" "vadj=$t" "hadj=$t vadj=$t" "hadj=$t vadj=$((15-t))"; do echo "$a: $(core/sim/obj/tb_board_short roms/rom.bin 6 out/sync/t nopic=1 noram=1 $a)"; done; done' > out/sync/result.txt; cut -d: -f3- out/sync/result.txt | sort | uniq -c; wc -l out/sync/result.txt
