#!/bin/sh
# on the build VM: tb.sh name frames [key=value ...]   ROM=set2 for set 2
n=$1; l=$2; shift 2; cd ~/imolagp; mkdir -p runs
exec docker run --rm --cpus 1 --network none -u $(id -u):$(id -g) -v $PWD:/w -w /w/core --entrypoint sim/obj/tb jtsim-flip2 /w/roms/${ROM:-set1}.bin $l /w/runs/$n "$@"
