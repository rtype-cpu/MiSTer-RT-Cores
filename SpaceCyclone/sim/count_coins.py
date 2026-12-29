#!/usr/bin/env python3
"""count_coins.py <writes.log of a run with timed= and watch=0x41E2>: how many credits did each press give?"""
import sys
ev = [l.split() for l in open(sys.argv[1])]; ev = [(float(a), b, c) for a, b, c in ev if b in ('coin1', 'coin2', 'ram')]
P = [e for e in ev if e[1] != 'ram' and e[2] != '00']; res = {}
for j, e in enumerate(P):
    end = P[j + 1][0] if j + 1 < len(P) else 1e9
    up = next(x[0] for x in ev if x[0] > e[0] and x[1] == e[1] and x[2] == '00'); c = 0; prev = None
    for x in ev:
        if x[1] == 'ram': v = int(x[2], 16); c += e[0] <= x[0] < end and prev is not None and v == prev + 1; prev = v
    res.setdefault((round(up - e[0], 2), e[1]), []).append(c)
print(len(P), 'presses,', sum(c == 1 for v in res.values() for c in v), 'gave exactly one credit;', len(res), 'lengths and buttons', '' if all(c == 1 for v in res.values() for c in v) else res)
