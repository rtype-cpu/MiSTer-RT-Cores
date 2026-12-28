#!/bin/bash
# longrun.sh: 12 pieces of 12 s of play at the real speed, 3 at a time; the same drawn points as MAME
cd "$(dirname "$0")"; mkdir -p r
for s in 0 3 6 9 12 15; do python3 gen.py $s 6000 > r/s$s; done
for s in 0 3 6 9 12 15; do for a in 1000 4000; do echo $s $a; done; done | xargs -P 3 -L1 bash -c 'timeout 1500 ./real.sh L$0_$1 r/s$0 $(($1+720)) "$(($1+300)),$(($1+700))" b $1'
