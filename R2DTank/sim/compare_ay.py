#!/usr/bin/env python3
"""compare_ay.py <writes.log> <other log> ...: where the writes to the two sound chips part from the
first log's, and for how much of the time the 14 registers of both chips hold the same values."""
import sys
import numpy as np
def load(f):
    w, t = [], []
    for l in open(f):
        a = l.split()
        if len(a) > 2 and a[1].startswith('ay'): w.append((int(a[1][2]), int(a[1][4], 16), int(a[2], 16))); t.append(float(a[0]))
    return w, np.array(t)
def states(w, t, g):
    r = np.zeros((2, 16), int); o = np.zeros((len(g), 2, 14), int); i = 0
    for k, x in enumerate(g):
        while i < len(w) and t[i] <= x: r[w[i][0], w[i][1]] = w[i][2]; i += 1
        o[k] = r[:, :14]
    return o
A, ta = load(sys.argv[1])
g = np.arange(9.5, ta[-1], .001); sa = states(A, ta, g)
for f in sys.argv[2:]:
    B, tb = load(f); s = []
    for c in (0, 1):
        a, b = [(x, y) for x, y in zip(A, ta) if x[0] == c], [(x, y) for x, y in zip(B, tb) if x[0] == c]
        i = next((i for i in range(min(len(a), len(b))) if a[i][0] != b[i][0]), min(len(a), len(b)))
        s.append(f'chip {c+1}: first {i} of {len(a)}/{len(b)} equal' + (f', part at {a[i][1]:.2f} s' if i < min(len(a), len(b)) else ''))
    d = (sa != states(B, tb, g)).any((1, 2))
    print(f'{f}: {"; ".join(s)}; registers equal in {100 - 100 * d.mean():.2f}% of the time')
