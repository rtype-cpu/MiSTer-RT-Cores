#!/bin/bash
# pauses.sh: random pauses at real speed, the drawing compared with MAME step by step
cd "$(dirname "$0")"; for a in "0 1000" "3 1500" "6 2000" "9 2500"; do echo $a; done | xargs -P 4 -L1 bash -c './real.sh P$0 r/s$0 $(($1+100)) "" bP $1 > r/P$0.log 2>&1'
for s in 0 3 6 9; do grep pauses r/P$s.log; n=$(wc -l < r/P$s); echo "seed $s: $n steps, different: $(paste -d'|' <(cut -d' ' -f1-4 r/P$s) <(head -$n r/m$s | cut -d' ' -f1-4) | awk -F'|' '$1!=$2' | wc -l)"; done
