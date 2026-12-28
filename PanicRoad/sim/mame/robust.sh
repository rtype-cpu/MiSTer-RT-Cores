#!/bin/bash
# robust.sh frames dsw2 script... : MAME against MAME with the processor 1 to 4 clocks slower or faster in each picture (133,333 clocks)
cd ~/panicr; export COL=1; f=$1; d=$2; shift 2
for s in "$@"; do n=rb_${s%.txt}; sim/mame.sh ${n}_0 $f $s 0xbf $d
for l in 1 2 4 -1 -2; do LAGE=$l sim/mame.sh ${n}_$l $f $s 0xbf $d; echo "$s $l $(docker run --rm --label panicr --network none -u $(id -u):$(id -g) -v $PWD:/w -w /w --entrypoint python3 jtsim-flip2 core/sim/compare.py out/${n}_$l/m out/${n}_0/m 2>/dev/null | grep -E '^pict|reg w' | cut -c1-170 | tr '\n' ' ')"; rm -rf out/${n}_$l; done; rm -rf out/${n}_0; done
