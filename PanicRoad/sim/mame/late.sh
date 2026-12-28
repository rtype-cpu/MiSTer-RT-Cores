#!/bin/bash
# late.sh run frames script dsw2 clocks... : the kept pictures of a run against MAME with its processor some clocks slower in each picture
cd ~/panicr; export COL=1; r=$1; f=$2; s=$3; d=$4; shift 4; mkdir -p out/late_$r
for l in "$@"; do LAGE=$l sim/mame.sh late_$r $f $s 0xbf $d; echo "== core against MAME with $l clocks of 133333 lost in each picture: $r"
docker run --rm --label panicr --network none -u $(id -u):$(id -g) -v $PWD:/w -w /w --entrypoint python3 jtsim-flip2 core/sim/compare.py out/$r/t out/late_$r/m; done | tee out/late_$r/result.txt; rm -f out/late_$r/*.ra[wm]
