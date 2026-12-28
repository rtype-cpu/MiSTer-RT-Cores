#!/bin/sh
# on the build VM: both.sh name frames script every [set2]: MAME and the core side by side, then the comparison
cd ~/imolagp; S=/w/core/sim/scripts/$3.txt; e=$4
[ "$5" = set2 ] && { M=SET=imolagpo; O=old=1; export ROM=set2; }
core/sim/mame.sh $1 $2 SCRIPT=$S EVERY=$e FIRST=$e $M & core/sim/tb.sh $1 $2 mame=1 script=$S every=$e first=$e $O; wait
echo "== $1 $2 frames, script $3, every $e $5"; docker run --rm --cpus 1 --network none -u $(id -u):$(id -g) -v $PWD:/w -w /w --entrypoint python3 jtsim-flip2 tools/cmp.py runs/$1.m.rec runs/$1.rec
[ -z "$KEEP" ] && rm -f runs/$1.m.rec runs/$1.rec runs/$1.wav; true
