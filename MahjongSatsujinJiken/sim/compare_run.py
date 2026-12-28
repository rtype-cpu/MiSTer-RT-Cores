#!/usr/bin/env python3
"""compare_run.py core_prefix mame_prefix [out.png]: compares two runs of tb and cap.lua.

Port writes: the list of the program's writes, without the samples (d0), whose number depends on the NMI, in order.
Pictures: frame n of the core with frames n-1, n, n+1 of MAME; frames where the blitter still draws are left out."""
import sys
import numpy as np
c, m = sys.argv[1:3]
S = (int(open(c + '.dim').read()), 512)

def load(p):
    i = np.loadtxt(p + '.idx', int, ndmin=2)
    return np.memmap(p + '.raw', '<u4', 'r').reshape((-1,) + S), i
def writes(p):
    w, fr, n = [], [], 0
    for l in open(p + '.log'):
        t, k, a, d = l.split()
        if k == 'frame': n += 1
        else: w.append((float(t), n, int(a, 16), int(d, 16)))
    return w
(cr, ci), (mr, mi) = load(c), load(m)
n = min(len(ci), len(mi))
memo = {}
def diff(i, j):
    k = (ci[i, 0], mi[j, 0])
    if k not in memo: memo[k] = int(((cr[k[0]] ^ mr[k[1]]) & 0xffffff != 0).sum())
    return memo[k]
exact = near = skipped = 0
bad = []
for i in range(n):
    if ci[i, 1]: skipped += 1; continue
    if diff(i, i) == 0: exact += 1
    elif any(0 <= i + k < n and diff(i, i + k) == 0 for k in (-1, 1)): near += 1
    else: bad.append((i, diff(i, i)))
print(f'pictures: {n} frames, {exact} equal, {near} equal one frame apart, {skipped} left out (drawing), {len(bad)} different', bad[:6])
cw, mw = writes(c), writes(m)
for name, f in (('blitter, tables, scroll', lambda a: a & 0xf0 in (0x20, 0x40, 0x50, 0x60, 0x70, 0xe0)), ('YM3812', lambda a: a & 0xf0 == 0x80), ('ports a0, b0', lambda a: a in (0xa0, 0xb0)), ('port 00', lambda a: a == 0), ('samples', lambda a: a == 0xd0)):
    x, y = ([w for w in q if f(w[2])] for q in (cw, mw))
    k = min(len(x), len(y)); d = next((i for i in range(k) if x[i][2:] != y[i][2:]), None)
    lag = np.array([a[0] - b[0] for a, b in zip(x[:d], y[:d])]) if k else np.zeros(1)
    print(f'{name}: {len(x)} / {len(y)} writes,', 'all equal in order' if d is None else f'first difference at {d}, frame {x[d][1]}: core {x[d][2]:02x}={x[d][3]:02x} MAME {y[d][2]:02x}={y[d][3]:02x}',
          f'time apart {lag.min():.1f} to {lag.max():.1f} us' if len(lag) else '')
