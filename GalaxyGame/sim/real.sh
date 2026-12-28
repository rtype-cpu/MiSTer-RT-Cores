#!/bin/bash
# real.sh <name> <script> <passes> <shots> <opts> <turbo until>
cd "$(dirname "$0")"; docker run --rm --network none --cpus 1 -u $(id -u):$(id -g) -v $PWD:/w -w /w --entrypoint /w/obj_all/tb jtsim-flip2 sw97.lst $2 $3 r/$1 "$4" "$5" $6
