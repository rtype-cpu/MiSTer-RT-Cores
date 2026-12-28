#!/bin/bash
# on the build VM: one.sh name frames every: one run on MAME and on the core, then the comparison
cd ~/vampire/core/sim; S=/w/core/sim/scripts/$1.txt
[ -s ../../runs/m_$1/writes.log ] && [ -z "$AGAIN" ] || ./mame.sh $1 $2 PIX=1 RAM=1 EVERY=$3 SCRIPT=$S > /dev/null
./tb.sh $1 $2 mame=1 ram=1 pix=1 every=$3 script=$S > /dev/null
{ echo "== $1"; docker run --rm --network none -v ~/vampire:/w -w /w/runs --entrypoint python3 jtsim-flip2 /w/core/sim/compare_run.py m_$1 s_$1; tail -1 ../../runs/s_$1/out; } > ../../runs/c_$1.txt 2>&1
