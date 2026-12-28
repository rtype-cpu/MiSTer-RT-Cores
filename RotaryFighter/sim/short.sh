#!/bin/bash
# short.sh: the same minute of play with Shorter Picture Off, 6 % and 12 % (own timing): every 20th picture must be the same
cd ~/rotaryfighter; sim/dbuild.sh || exit 1; P=$(seq -s, 20 20 3590)
for x in ${ONLY:+"$ONLY"} "2 long-r dsw=131" "0 long-s0 overlay=1" "1 long-s1 red=1"; do set -- $x; g=$1 n=$2; shift 2
 for s in 0 1 2; do (D=real/short/$n-$s; mkdir -p $D; TO=14000 sim/tb.sh $g - 3600 real=1 flip=1 ev=sim/$n.ev ppm=$P pdir=$D sh=$s ha=$((s*4)) va=$((s*5)) "$@" > $D/log.txt 2>&1) & done; wait
 for s in 1 2; do k=0 b=0; for f in real/short/$n-0/*.ppm; do k=$((k+1)); cmp -s $f real/short/$n-$s/${f##*/} || { b=$((b+1)); echo "differs: $n $s ${f##*/}"; }; done; echo "$n short $s: $k pictures, $b differ, $(cat real/short/$n-0/*.ppm | md5sum | cut -c1-8)"; done; done; cat real/short/*/log.txt
