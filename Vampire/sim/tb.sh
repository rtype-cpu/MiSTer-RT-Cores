#!/bin/bash
# on the build VM: tb.sh name frames [key=value ...]     settings: see tb.cpp
n=$1; l=$2; shift 2; cd ~/vampire; rm -rf runs/s_$n; mkdir -p runs/s_$n
docker run --rm --name vampire_s_$n --cpus 1 --network none -u $(id -u):$(id -g) -v $PWD:/w -w /w --entrypoint /w/core/sim/${OBJ:-obj}/tb jtsim-flip2 /w/roms/vampire.bin $l /w/runs/s_$n/f log=/w/runs/s_$n/writes.log "$@" > runs/s_$n/out 2>&1; cat runs/s_$n/out
