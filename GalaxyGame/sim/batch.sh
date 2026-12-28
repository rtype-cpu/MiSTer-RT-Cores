#!/bin/bash
# batch.sh <passes> <seeds...>: core and MAME, 4 at a time
cd "$(dirname "$0")"; N=$1; shift; mkdir -p r
for s in $@; do python3 gen.py $s $N > r/s$s; done
R="docker run --rm --network none --cpus 1 -u $(id -u):$(id -g) -v $PWD:/w -w /w --entrypoint /w/obj_batch/tb jtsim-flip2"
{ for s in $@; do echo "$R sw97.lst r/s$s $N r/c$s"; echo "./mame.sh r/s$s r/m$s $N"; done; } | xargs -P 4 -I{} bash -c "{}"
python3 cmp.py r $@
