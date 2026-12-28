#!/usr/bin/env python3
"""resets.py prefix...: the pictures after each reset against those of the first start of all runs (files .crc)"""
import sys
from collections import Counter
runs = []
for p in sys.argv[1:]:
    cur = None; segs = []
    for l in open(p + '.crc'):
        f, b, r, h = l.split()
        if r == '1': cur = None; continue
        if cur is None or segs[-1][0] != b: segs.append((b, [])); cur = 1
        s = segs[-1][1]
        if not s or s[-1][0] != h: s.append([h, 1])
        else: s[-1][1] += 1
    runs += [(p, i, s) for i, (_, s) in enumerate(segs)]
full = max(runs, key=lambda r: sum(n for _, n in r[2]))[2]; ref = [h for h, _ in full]
print('reference', len(ref), 'pictures; start:', [n for _, n in full[:12]])
for p, i, s in runs:
    a = [h for h, _ in s][1:-1]; k = 0          # the first and last are cut by the resets
    j = ref.index(a[0]) if a and a[0] in ref else -1
    while j >= 0 and k < len(a) and j + k < len(ref) and a[k] == ref[j + k]: k += 1
    print(p.split('/')[-1], i, 'frames', sum(n for _, n in s), 'different pictures', len(a), 'from', j, 'the same in a row', k, 'first lengths', [n for _, n in s[:7]])
