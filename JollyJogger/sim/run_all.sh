#!/bin/bash
# Whole runs from power-on in the core, with the inputs of a MAME run of run_caps.sh.
# The core runs on MAME's interrupt times, see tb.cpp. MODE=near=30 lets it run freely.
# usage: run_all.sh <image folder> <capture folder> <output folder> <frames> [set/run ...]
I=$1 C=$2 O=$3 N=$4; shift 4; H=$(cd "$(dirname "$0")" && pwd); mkdir -p "$O"
for r in "$@"; do s=${r%/*} k=${r#*/}; g=0; [ $s = fspiderb ] && g=1
  nice "$H/obj/tb" "$I/$s.bin" $g $N "$O/${s}_$k" every=30 first=30 ${MODE:-mame=30} log="$O/${s}_$k.log" script="$C/$s/$k/script.txt" > "$O/${s}_$k.out" 2>&1 &
  while [ "$(jobs -r | wc -l)" -ge "${JOBS:-$(nproc)}" ]; do wait -n; done
done; wait
