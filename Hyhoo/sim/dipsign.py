#!/usr/bin/env python3
"""dipsign.py default_run run ... : where the core's program does something else than with the default switches.
Start-up screen: the program prints the switches there. After that: first write that differs, without samples."""
import sys
def load(n):
    f, L = 0, []
    for l in open(f'out/{n}/t.log'):
        t, k, a, d = l.split()
        if k == 'frame': f += 1
        elif a != 'd0' and f < 2400: L.append((f, a, d))
    return L
def split(L, s): return [x for x in L if x[0] < s], [x[1:] for x in L if x[0] >= s], [x[0] for x in L if x[0] >= s]
s = int(sys.argv[1]); b = split(load(sys.argv[2]), s)
for n in sys.argv[3:]:
    c = split(load(n), s)
    boot = next((x[0] for x, y in zip(b[0], c[0]) if x[1:] != y[1:]), None)
    k = next((i for i, (x, y) in enumerate(zip(b[1], c[1])) if x != y), None)
    print(n, 'switch screen differs from frame', boot, '| game differs from frame', c[2][k] if k is not None else None, '| credits, blits:', sum(1 for x in c[1] if x[0] == '95'), 'against', sum(1 for x in b[1] if x[0] == '95'))
