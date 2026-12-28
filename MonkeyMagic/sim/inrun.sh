#!/bin/bash
# inrun.sh <name> <infast|infull> <arguments>: one tb_input run, result in res/<name>.out
n=$1 m=$2; shift 2; docker run --rm --init --name mmi_$n --cpus 1 -u $(id -u) -v $PWD:/w -w /w --entrypoint sim/obj_$m/tb jtsim-flip2 rom/img.bin "$@" > res/$n.out 2>&1; cat res/$n.out
