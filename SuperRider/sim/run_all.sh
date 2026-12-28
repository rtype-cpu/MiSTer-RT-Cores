#!/bin/bash
# Whole runs from power-on, core against MAME.
# usage: run_all.sh <folder with ROM zips> <folder with ROM images> <output folder> [jobs]
# MAME must be 0.276 or later (older ones have other processor clocks).
R=$(realpath "$1"); I=$(realpath "$2"); mkdir -p "$3"; O=$(realpath "$3"); J=${4:-$(nproc)}; TB=$(realpath "${TB:-$(dirname "$0")/obj/tb}")
cd "$(dirname "$0")" || exit 1
RUNS=${RUNS:-attract:4000 play:5400 two:5400 tour:5400}
one() { s=suprridr; IFS=: read -r k n <<< "$1"; f=scripts/$k.txt; t=; unset SCRIPT; [ -f $f ] && export SCRIPT=$f && t="script=$f"
  FIRST=10 EVERY=10 LAST=$n RAM=1 ./mame.sh "$R" $s "$O/mame/$k" > /dev/null
  mkdir -p "$O/core/$k"; $TB "$I/$s.bin" $n "$O/core/$k/r" rate=1 ram=1 first=10 every=10 log="$O/core/$k/r.log" $t > "$O/core/$k/out" 2>&1
  { echo "== $k $n frames"; ./compare_run.py "$O/mame/$k" "$O/core/$k/r"; } > "$O/$k.result" 2>&1
}
for r in $RUNS; do one $r & while [ "$(jobs -r | wc -l)" -ge "$J" ]; do wait -n; done; done; wait
cat "$O"/*.result | tee "$O/results.txt"
