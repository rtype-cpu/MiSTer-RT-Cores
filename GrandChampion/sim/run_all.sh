#!/bin/bash
# Whole runs from power-on, several at a time, each compared with its run in MAME (run_cap.sh).
# usage: run_all.sh <folder with .bin images> <MAME folder> <output folder> <jobs> set:script:frames ...      MAME=0: as on the board. OPT="flip=1": more for tb
R=$1; C=$2; O=$3; J=$4; shift 4; H=$(dirname "$0"); T=$O/tb_$(hostname)_$$; mkdir -p "$O"; cp "$H/${OBJ:-obj}/tb" "$T"
one() { IFS=: read -r s k n <<< "$1"; d=$O/$s/$k; rm -rf "$d"; mkdir -p "$d"
  "$T" "$R/$s.bin" "$n" "$d" mame=${MAME:-1} every=60 $OPT script="$H/scripts/$k.txt" log="$d/writes.txt" > "$d/out.txt" 2>&1
  "$H/compare_run.py" "$C/$s/$k" "$d" > "$d/result.txt" 2>&1; }
for r in "$@"; do one "$r" & while [ "$(jobs -r | wc -l)" -ge "$J" ]; do wait -n; done; done; wait; rm -f "$T"