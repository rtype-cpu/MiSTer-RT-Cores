#!/bin/bash
# One whole game against MAME, everything in one go.
# usage: job.sh <tb> <rompath> <outdir> <pictures> <set> <kind> <ref|core|split|all>     kinds: attract play1 two dip
T=$1; R=$2; O=$3; N=$4; s=$5; k=$6; W=${7:-all}; cd "$(dirname "$0")"; . ./inputs.sh
case $s in equites*) m=0 i=0C j=F0;; gekisou) m=2 i=00;; *) m=1 i=40 j=BC;; esac
case $k in attract) I=;; play1) I=$P1;; two) I=$P2;; dip) I=$P3; i=$j; export DIPS="IN1:fc00:${j}00";; esac
[[ $W = ref || $W = all ]] && ./run_all.sh "$R" "$O" $k "$I" $s
[[ $W = core || $W = all ]] && ./run_games.sh "$T" "$O" $k $N "$I" $s:$m:$i
[[ $W = split || $W = all ]] && SPLIT=1 ./run_all.sh "$R" "$O" $k "$I" $s
touch "$O/$s/$k/done.$W"
