#!/bin/bash
# Whole runs from power-on, core against MAME.
# usage: run_all.sh <folder with ROM zips> <ROM image> <output folder> [jobs]
# RUNS: name:frames, the name is a file in scripts/ or "demo"; "table" is wired as a table cabinet
R=$(realpath "$1"); I=$(realpath "$2"); mkdir -p "$3"; O=$(realpath "$3"); J=${4:-2}; TB=$(realpath "${TB:-$(dirname "$0")/obj/tb}")
cd "$(dirname "$0")" || exit 1
RUNS=${RUNS:-demo:4500 play:4500 two:4500 coins:1900 dip00:3000 dip5D:3000 dipA2:3000 dipFF:3000 table:1500}
one() { IFS=: read -r k n <<< "$1"; f=scripts/$k.txt; t=; unset SCRIPT; [ -f $f ] && export SCRIPT=$f && t="script=$f"; [ $k = table ] && export TABLE=1
  FIRST=10 EVERY=10 LAST=$n RAM=1 ./mame.sh "$R" tankbust "$O/mame/$k" > /dev/null
  mkdir -p "$O/core/$k"; $TB "$I" $n "$O/core/$k/r" rate=1 rules=1 ram=1 first=10 every=10 log="$O/core/$k/r.log" $t > "$O/core/$k/out" 2>&1
  { echo "== $k $n frames"; ./compare_run.py "$O/mame/$k" "$O/core/$k/r"; } > "$O/$k.result" 2>&1
}
for r in $RUNS; do one $r & while [ "$(jobs -r | wc -l)" -ge "$J" ]; do wait -n; done; done; wait
cat "$O"/*.result | tee "$O/results.txt"
