#!/bin/bash
# turn.sh: the same play with Flip Screen off and on; the pictures must be exact half turns
cd ~/rotaryfighter; P=$(seq -s, 20 60 8990)
for x in "2 r-two3-cocktail" "2 r-play1" "0 s0-two3-cocktail" "0 s0-play1" "1 s1-two3-cocktail" "1 s1-play1"; do set -- $x; for f in 0 1; do D=real/turn/$2-$f; mkdir -p $D; TO=3000 sim/tb.sh $1 cap/$2.bin 9000 ppm=$P pdir=$D flip=$f overlay=1 | tail -1; done; done
