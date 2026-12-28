#!/bin/bash
cd "$(dirname "$0")"
seq 0 15 | xargs -P 4 -I{} docker run --rm --network none --cpus 1 -u $(id -u):$(id -g) -v $PWD:/w -w /w --entrypoint /w/obj_all/tb jtsim-flip2 sw97.lst r/s{} 6000 r/c{} "" b
python3 cmp.py r $(seq 0 15)
