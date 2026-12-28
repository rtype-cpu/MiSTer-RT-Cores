#!/bin/bash
# Whole runs from power-on, core against MAME. The stages can run on different machines:
#   run_all.sh mame    <folder with the ROM zip> <output folder> [jobs]   MAME=<program>
#   run_all.sh core    <ROM image> <output folder> [jobs]                 TB=<program>
#   run_all.sh stock   <folder with the ROM zip> <output folder> [jobs]   MAME=<unchanged MAME 0.276>
#   run_all.sh look    <ROM image> <output folder> [jobs]   the picture circuit with look=1, fed
#                      with the memory of each picture of the stage stock
#   run_all.sh compare <output folder>
# MAME has to be 0.276 with sim/mame/taxidriv.patch: TAXI_BOARD=1 draws the board's picture
# (docs/picture.md), TAXI_Q and TAXI_SYNC let its processors run in step.
# RUNS="name:pictures[:every] ..." picks the runs.
cd "$(dirname "$0")" || exit 1
SW=; for i in $(seq -w 0 15); do SW="$SW switch_$i:900"; done
RUNS=${RUNS:-drive:4700 demo:3700 set:3400 two:3600 credits:640:5 free:1000 $SW}
stage=$1; shift
one_mame() { IFS=: read -r k n e <<< "$1"; unset SCRIPT; [ -f scripts/$k.txt ] && export SCRIPT=scripts/$k.txt
  FIRST=10 EVERY=${e:-10} LAST=$n RAM=1 TAXI_BOARD=1 TAXI_SYNC=1 TAXI_Q=4000000 ./mame.sh "$R" taxidriv "$O/mame/$k" > /dev/null; }
one_stock() { IFS=: read -r k n e <<< "$1"; unset SCRIPT; [ -f scripts/$k.txt ] && export SCRIPT=scripts/$k.txt
  FIRST=10 EVERY=${e:-10} LAST=$n RAM=1 OWN=1 ./mame.sh "$R" taxidriv "$O/stock/$k" > /dev/null; }
one_look() { k=${1%%:*}; mkdir -p "$O/look/$k"; ls "$O/stock/$k"/f*.ram > "$O/look/$k/list"
  $TB "$R" 1 "$O/look/$k/s" look=1 states="$O/look/$k/list" > "$O/look/$k/out" 2>&1 && touch "$O/look/$k/done"; }
one_core() { IFS=: read -r k n e <<< "$1"; mkdir -p "$O/core/$k"; [ -f "$O/core/$k/done" ] && return; t=; [ -f scripts/$k.txt ] && t="script=scripts/$k.txt"
  $TB "$R" $n "$O/core/$k/r" rate=1 late=120 sync=2 ssync=4 ram=1 first=10 every=${e:-10} log="$O/core/$k/r.log" $t $OPT > "$O/core/$k/out" 2>&1 && touch "$O/core/$k/done"; }
case $stage in
mame|core|stock|look)
  R=$(realpath "$1"); mkdir -p "$2"; O=$(realpath "$2"); J=${3:-$(nproc)}; TB=$(realpath "${TB:-obj/tb}")
  for r in $RUNS; do one_$stage $r & while [ "$(jobs -r | wc -l)" -ge "$J" ]; do wait -n; done; done; wait ;;
compare)
  O=$(realpath "$1")
  for r in $RUNS; do k=${r%%:*}; [ -f "$O/core/$k/done" ] || continue
    s=; [ -d "$O/states/$k" ] && s="$O/states/$k"
    { echo "== $k"; ./compare_run.py "$O/mame/$k" "$O/core/$k/r" $s; } > "$O/$k.result" 2>&1; cat "$O/$k.result"; done ;;
esac
