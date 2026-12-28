#!/bin/bash
# run_all.sh <zips> <images> <output folder> [jobs]: whole games from power-on, core against MAME
# RUNS: set:script:frames, script "none" for the demo
cd "$(dirname "$0")" || exit 1
Z=$1 I=$2 O=$3 J=${4:-$(nproc)}; mkdir -p "$O"
RUNS=${RUNS:-"skyfox:long:6000 exerizer:long:6000 skyfox:longflip:4000 exerizerb:none:4000"}
one() { IFS=: read -r s k n <<< "$1"; d=$O/${s}_$k; rm -rf "$d"; mkdir -p "$d"; f=; [ "$k" != none ] && f=scripts/$k.txt
  SCRIPT=$f EVERY=60 NEAR=9 LAST=$((n + 10)) ./mame.sh "$Z" "$s" "$d/mame"
  ./obj/tb "$I/$s.bin" "$n" "$d/core" every=60 near=2 log="$d/core.log" ${f:+script=$f} > "$d/core.out" 2>&1
  { echo "== $1"; cat "$d/core.out"; ./compare_run.py "$d/mame" "$d/core"; ./compare_sound.py "$d/mame/mame.wav" "$d/core.s16"; } > "$O/${s}_$k.txt" 2>&1; }
for r in $RUNS; do one "$r" & while [ "$(jobs -r | wc -l)" -ge "$J" ]; do wait -n; done; done; wait; cat "$O"/*.txt
