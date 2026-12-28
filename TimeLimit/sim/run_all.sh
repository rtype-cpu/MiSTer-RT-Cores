#!/bin/bash
# Whole runs from power-on, core against MAME.
# usage: run_all.sh <folder with ROM zips> <folder with ROM images> <output folder> [jobs]
# MAME must be 0.276 or later (older ones have other processor clocks).
R=$(realpath "$1"); I=$(realpath "$2"); mkdir -p "$3"; O=$(realpath "$3"); J=${4:-$(nproc)}; TB=$(realpath "${TB:-$(dirname "$0")/obj/tb}")
cd "$(dirname "$0")" || exit 1
RUNS=${RUNS:-timelimt:attract:4000 progress:attract:4000 timelimt:play:5400 progress:play:5400 timelimt:two:5400 progress:two:5400}
one() { IFS=: read -r s k n <<< "$1"; f=scripts/${k}_$s.txt; t=; unset SCRIPT; [ -f $f ] && export SCRIPT=$f && t="script=$f"
  FIRST=10 EVERY=10 LAST=$n RAM=1 ./mame.sh "$R" $s "$O/mame/${s}_$k" > /dev/null
  mkdir -p "$O/core/${s}_$k"; $TB "$I/$s.bin" $n "$O/core/${s}_$k/r" rate=1 ram=1 first=10 every=10 log="$O/core/${s}_$k/r.log" $t > "$O/core/${s}_$k/out" 2>&1
  { echo "== $s $k $n frames"; ./compare_run.py "$O/mame/${s}_$k" "$O/core/${s}_$k/r"; } > "$O/${s}_$k.result" 2>&1
}
for r in $RUNS; do one $r & while [ "$(jobs -r | wc -l)" -ge "$J" ]; do wait -n; done; done; wait
cat "$O"/*.result | tee "$O/results.txt"
