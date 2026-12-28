#!/bin/bash
# bullet.sh: the same play with slow and fast bullets, MAME captures and comparison
cd ~/rotaryfighter; mkdir -p ev res cap; for f in 0 2; do n=s1-bullet-$f; printf '0 fast %d\n300 coin 1\n306 coin 0\n340 start1 1\n346 start1 0\n' $f > ev/$n; for k in $(seq 800 100 2900); do echo "$k fire 1"; echo "$((k+4)) fire 0"; done >> ev/$n
 sim/mcap.sh sstrangr2 $n 3000 PIX=20 EV=/w/ev/$n > /dev/null; done; sed -i 's/$//' ev/s1-bullet-0
[ -x sim/obj2/tb ] || sim/dbuild.sh; for f in 0 2; do TO=900 sim/tb.sh 1 cap/s1-bullet-$f.bin 3000 pk=20 > res/s1-bullet-$f.txt 2>&1; tail -1 res/s1-bullet-$f.txt; done; echo finished
