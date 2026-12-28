#!/usr/bin/env python3
"""regs.py log : what the program writes to each register"""
import sys, collections
r = collections.defaultdict(collections.Counter)
for l in open(sys.argv[1]):
    t = l.split()
    if len(t) == 4 and t[1] in ('main', 'snd'): r[t[1] + ' ' + t[2]][t[3]] += 1
for k in sorted(r): print(k, sum(r[k].values()), len(r[k]), ' '.join(f'{a}:{b}' for a, b in r[k].most_common(9)))
