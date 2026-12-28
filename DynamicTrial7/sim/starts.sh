#!/bin/bash
# many starts: the reset ends at a different clock each time, random contents (seed); all memory hashes must be the same
cd ~/dt7; export OBJ=obj0 ROM=romp.bin
sim/run.sh adj 80 script=/w/play/adj.txt >/dev/null
for r in 1 17777 100001 271828 555555 999983 1358207 1400000 2000003 2718281; do sim/run.sh st$r 70 rst=$r seed=$((r%97+2)) > /dev/null; done
for r in out/st*.hash; do cut -d' ' -f1,3 $r | tail -n +3 | md5sum; done | sort | uniq -c > out/starts.res
cut -d' ' -f3 out/st1.hash | sort -u | wc -l >> out/starts.res
