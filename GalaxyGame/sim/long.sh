#!/bin/bash
# long.sh <seed> <steps> <name>: one piece at the real speed, with the monitor
cd "$(dirname "$0")"; D="docker run --rm --network none --cpus 1 -u $(id -u):$(id -g) -e HOME=/tmp -e CCACHE_DISABLE=1 -v $HOME/galgame:/g -w /g/sim --entrypoint"
$D bash jtsim-flip2 build.sh; python3 gen.py $1 36300 > s$1; (time $D obj_all/tb jtsim-flip2 sw97.lst s$1 $2 $3 "${4:-}" bM 0) 2>&1 | tee $3.log
