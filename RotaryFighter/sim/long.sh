#!/bin/bash
# long.sh: 5 minutes of each game with the board's own timing, sound and pictures to real/long-*
cd ~/rotaryfighter; [ -x sim/obj2/tb ] || sim/dbuild.sh; P=$(seq -s, 60 60 17890)
for x in "2 long-r dsw=131 flip=1 sh=1 ha=10" "0 long-s0 overlay=1 flip=1 sh=1 ha=11" "1 long-s1 red=1 flip=1 sh=1 ha=11"; do set -- $x; g=$1 n=$2; shift 2; mkdir -p real/$n
 TO=14000 sim/tb.sh $g - 17892 real=1 ev=sim/$n.ev ppm=$P pdir=real/$n s16=real/$n/a.s16 "$@" > real/$n/log.txt 2>&1 & done; wait; echo done
