#!/bin/bash
# dips.sh: score put just under a limit, to see what each switch value does
cd ~/rotaryfighter; O=obj3; D=real/dips; mkdir -p $D
r() { echo "== $1"; shift; OBJ=$O TO=600 sim/tb.sh "$@" | grep "^  pic"; }
r "bonus 1000 (04=1), score 0990" 2 cap/r-play1.bin 2000 fdsw=135 pokeat=900 lo=144 hi=9
r "bonus 1500 (04=0), score 0990" 2 cap/r-play1.bin 2000 fdsw=131 pokeat=900 lo=144 hi=9
r "bonus 1500 (04=0), score 1490" 2 cap/r-play1.bin 2000 fdsw=131 pokeat=900 lo=144 hi=20
for x in "0x40 2500" "0x20 2500" "0x20 3500" "0x00 3500" "0x00 4500" "0x60 4500"; do set -- $x; r "reward $1 credit, score $2" 2 cap/r-two3-upright.bin 9000 fdsw=$((131+16+$1)) pokeat=600 lo=0 hi=$((16#${2:0:2})); done
r "reward 0x40 prize, score 2500" 2 cap/r-two3-upright.bin 9000 fdsw=$((131+64)) pokeat=600 lo=0 hi=37
for g in 0 1; do for x in "17 153 0" "25 153 0" "25 153 1" "17 153 1" "25 153 2" "24 153 2" "26 153 3" "27 153 4"; do set -- $x; OBJ=$O TO=600 sim/tb.sh $g cap/s$g-play1.bin 1500 fdsw=$1 pokeat=900 lo=$2 hi=$3 ppm=905,1450 pdir=$D >/dev/null; mv $D/p905.ppm $D/s$g-$1-$3-a.ppm; mv $D/p1450.ppm $D/s$g-$1-$3-b.ppm; done; done; echo done
