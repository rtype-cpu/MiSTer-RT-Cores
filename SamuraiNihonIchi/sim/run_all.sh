#!/bin/bash
# Whole runs from power-on, core against MAME. Uses the copies made by make_sets.py.
# usage: run_all.sh <make_sets folder> <output folder> [jobs]      RUNS="set:script:frames ..." EVERY=60 RATE60=0 (the real rate)
R=$(realpath "$1"); mkdir -p "$2"; O=$(realpath "$2"); cd "$(dirname "$0")" || exit 1; J=${3:-$(nproc)}; export EVERY=${EVERY:-60} FIRST=${EVERY:-60}
one() { IFS=: read -r s k n <<< "$1"; mkdir -p "$O/core"
  case $s in tsamurai*|ladymstr*|nunchaku|yamagchi) g=0;; the26thz) g=5;; vsgongf) g=2;; ringfgt) g=6;; ringfgta) g=10;; *) g=1;; esac
  d2=0xfc; case $s in vsgongf|ringfgt*) d2=0;; m660*|alphaxz|the26thz) d2=0x9c;; esac
  [ -n "$NOMAME" ] || ./run_caps.sh "$R/zips" "$O/mame" $k $n $s > /dev/null
  f=scripts/$k.txt; [ -f scripts/${k}_$s.txt ] && f=scripts/${k}_$s.txt; [ -f $f ] && f="script=$f" || f=
  rm -f "$O/core/${s}_${k}"_*; ./obj/tb "$R/img/$s.bin" $g $n "$O/core/${s}_$k" dsw2=$d2 near=$EVERY first=999999 rate60=${RATE60:-1} log="$O/core/${s}_$k.log" $f > "$O/core/${s}_$k.out" 2>&1
  { echo "== $s $k $n"; ./compare_run.py "$O/mame/$s/$k" "$O/core/${s}_$k"; cat "$O/core/${s}_$k.out"; } > "$O/${s}_$k.result" 2>&1
}
for r in $RUNS; do one $r & while [ "$(jobs -r | wc -l)" -ge "$J" ]; do wait -n; done; done; wait
for r in $RUNS; do IFS=: read -r s k n <<< "$r"; cat "$O/${s}_$k.result"; done
