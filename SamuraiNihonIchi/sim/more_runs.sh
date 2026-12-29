#!/bin/bash
# The second round of whole runs. usage: more_runs.sh <make_sets folder> <output folder> <jobs> <part>     parts: 1 play and two players, 2 and 3 settings
# more_runs.sh <folder made with "keep"> <output folder> <jobs> long     five minutes with the real picture rate and the programs' own random numbers
cd "$(dirname "$0")" || exit 1; R=$(realpath "$1"); mkdir -p "$2"; O=$(realpath "$2")
N="tsamuraia tsamuraih ladymstra nunchaku m660j m660b the26thz ringfgt ringfgta"
case $4 in
1) L="yamagchi:two:4700"; for s in $N; do L="$L $s:play:3720"; done
   for s in $N ladymstr alphaxz; do case $s in ring*) f=1500;; *) f=2400;; esac; L="$L $s:two:$f"; done
   for s in tsamurai ladymstr yamagchi m660 alphaxz; do L="$L $s:bonus:2400"; done;;
2) L=; for s in tsamuraia tsamuraih ladymstra nunchaku ringfgt; do for i in 0 1 2 3 4 5 6 7; do L="$L $s:dips$i:900"; done; done;;
3) L=; for s in m660j m660b the26thz alphaxz ringfgta; do for i in 0 1 2 3 4 5 6 7; do L="$L $s:dips$i:900"; done; done;;
long) mkdir -p "$O/core"
   for x in tsamurai:0:0xfc m660:1:0x9c vsgongf:2:0; do IFS=: read -r s g d <<< "$x"
     ./obj/tb "$R/img/$s.bin" $g 17760 "$O/core/${s}_long" dsw2=$d near=600 first=999999 log="$O/core/${s}_long.log" script=scripts/long.txt > "$O/${s}_long.out" 2>&1 & done; wait; exit;;
esac
RUNS="$L" ./run_all.sh "$R" "$O" "$3"
