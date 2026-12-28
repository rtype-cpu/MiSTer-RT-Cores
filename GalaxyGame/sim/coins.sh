#!/bin/bash
# coins.sh: a: 0.02, 0.02, 0.1, 0.5 s; b: 2 s; each button alone
cd "$(dirname "$0")"; mkdir -p r; for q in b a; do for p in 1 2; do for n in 10 25; do echo k_p${p}_$n$q; done; done; done | xargs -P 4 -I{} bash -c './real.sh {} {}.txt 100000 "" Jb 0 > r/{}.log 2>&1'
./real.sh k_both k_p1_10a.txt 100000 "" Jbc 0 > r/k_both.log 2>&1
for f in r/k_*.log; do echo "$f: $(grep games $f | cut -d' ' -f1,5,6 | tr '\n' ' ')"; done
