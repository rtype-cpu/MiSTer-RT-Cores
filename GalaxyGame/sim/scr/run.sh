#!/bin/bash
# run.sh [source file]: 5 x 200 position changes, then every dot in the 8 picture modes
cd "$(dirname "$0")"; S=${1:-../../rtl/screen.sv}; O=obj_$(basename "$S" .sv)
D="docker run --rm --network none --cpus 1 -u $(id -u):$(id -g) -e HOME=/tmp -e CCACHE_DISABLE=1 -v $HOME/galgame:/g -w /g/sim/scr"
$D --entrypoint verilator jtsim-flip2 --cc --exe --build -j 2 -O3 -Wno-fatal --x-assign 0 --x-initial 0 --top-module screen -Mdir $O --prefix Vscreen $S /g/sim/scr/scr.cpp -CFLAGS "-O3 -std=c++20" -o scr > $O.log 2>&1 || { grep -A3 rror $O.log; exit 1; }
{ for s in 1 2 3 4 5; do echo 0 200 $s; done; for m in 1 2 3 4 5 6 7 8; do echo $m; done; } | xargs -P ${P:-4} -L1 $D --entrypoint $O/scr jtsim-flip2
