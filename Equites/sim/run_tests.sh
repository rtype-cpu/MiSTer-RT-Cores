#!/bin/bash
# Whole games against MAME: demo, play, two players, changed switches.
# usage: run_tests.sh <tb> <outdir> <pictures> <set:mod:in1:in1 with changed switches> ...    first run_all.sh for the same kinds
T=$1; O=$2; N=$3; shift 3; cd "$(dirname "$0")"; . ./inputs.sh
for a in "$@"; do IFS=: read s m i j <<< "$a"
  ./run_games.sh "$T" "$O" attract $N "" $s:$m:$i &
  ./run_games.sh "$T" "$O" play1 $N "$P1" $s:$m:$i &
  ./run_games.sh "$T" "$O" two $N "$P2" $s:$m:$i &
  [ -n "$j" ] && ./run_games.sh "$T" "$O" dip $N "$P3" $s:$m:$j &
done; wait
