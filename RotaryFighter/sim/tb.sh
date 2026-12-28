#!/bin/bash
# tb.sh <game> <cap|-> <frames> [key=value]: one comparison on the build VM
cd ~/rotaryfighter; g=$1; shift; [ -x sim/obj2/tb ] || OBJ=obj; exec docker run --rm --cpus 1 -u $(id -u) -v $PWD:/w -w /w --entrypoint timeout jtsim-flip2 ${TO:-55} sim/${OBJ:-obj2}/tb rom/img$g.bin $g "$@"
