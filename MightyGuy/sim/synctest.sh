#!/bin/bash
# on the build VM: synctest.sh file.sv name : all positions, then random changes
cd ~/mightguy; mkdir -p sy_$2; docker run --rm --network none --cpus 1 -u $(id -u):$(id -g) -e HOME=/tmp -v $PWD:/w -w /w --entrypoint sh jtsim-flip2 -c "
for k in sync sync_change; do verilator --cc --exe --build -O3 -Wno-fatal --top-module video_timing -Mdir sy_$2/\$k -o tb $1 /w/core/sim/\$k.cpp > sy_$2/\$k.log 2>&1; ./sy_$2/\$k/tb; done; for s in 3000; do ./sy_$2/sync_change/tb \$s; done"
