#!/usr/bin/env python3
"""compare_run.py core_prefix mame_prefix [lasso]: compares two runs of tb and cap.lua, frame by frame."""
import sys
import numpy as np
c, m = sys.argv[1:3]; lasso = 'lasso' in sys.argv[3:]; turned = 'turned' in sys.argv[3:]     # turned: the core ran with flip=1
load = lambda p: (np.memmap(p + '.raw', '<u4', 'r').reshape(-1, 224, 256), np.loadtxt(p + '.idx', int), np.memmap(p + '.ram', 'u1', 'r').reshape(-1, 0x1800))
(cr, ci, ca), (mr, mi, ma) = load(c), load(m)
n = min(len(ci), len(mi)); memo = {}
def diff(i, j):
    k = (ci[i], mi[j])
    if k not in memo: memo[k] = int(((cr[k[0]] ^ (mr[k[1]][::-1, ::-1] if turned else mr[k[1]])) & 0xffffff != 0).sum())
    return memo[k]
exact, near, bad = 0, 0, []
fast = len(cr) == 1 and n > 1                       # a run without pictures
if 'still' in sys.argv[3:]:                         # MAME hands out each picture one frame later
    q = [i for i in range(n - 1) if (cr[ci[i]] ^ (mr[mi[i + 1]][::-1, ::-1] if turned else mr[mi[i + 1]])).__and__(0xffffff).any()]
    print(f'pictures drawn from standing memory: {n - 1 - len(q)} of {n - 1} equal in every dot {[(i, int((((cr[ci[i]] ^ (mr[mi[i + 1]][::-1, ::-1] if turned else mr[mi[i + 1]])) & 0xffffff) != 0).sum())) for i in q[:12]]}')
    n0 = n
first = max([int(x[5:]) for x in sys.argv[3:] if x.startswith('from=')] + [0])
for i in range(first, 0 if fast or 'still' in sys.argv[3:] else n):
    if diff(i, i) == 0: exact += 1
    elif any(0 <= i + k < n and diff(i, i + k) == 0 for k in (-1, 1)): near += 1
    else: bad.append((i, diff(i, i)))
if 'still' not in sys.argv[3:]: print(f'pictures: none in this run, {n} frames of memory' if fast else f'pictures: {n - first} frames, {exact} equal, {near} equal to the one before or after, {len(bad)} different {bad[:8]}')
parts = [('work RAM', 0, 0x100), ('RAM 200-3ff', 0x200, 0x400), ('tiles', 0x400, 0xc00), ('sprites', 0xc00, 0xc80) if lasso else ('sprites', 0x1000, 0x1100)] + ([('shared RAM', 0x1000, 0x1800)] if lasso else [])
for name, a, b in parts:
    d = (ca[:n, a:b] != ma[:n, a:b]).sum(1); w = np.nonzero(d)[0]
    print(f'{name}: {n - len(w)} of {n} frames equal' + (f', first difference frame {w[0]} at {a + np.nonzero(ca[w[0], a:b] != ma[w[0], a:b])[0][0]:04x}, last {w[-1]}, most {d.max()} bytes' if len(w) else ''))
def writes(p):
    w = {}
    for l in open(p + '.log'):
        f, k, a, d = l.split()
        if k == 'main': k = 'main ' + a
        elif not lasso and a in ('08', '14'): k = 'snd ports 08, 14'          # nothing there; the first value is a register nobody has set
        w.setdefault(k, []).append((int(f), a, d))
    return w
cw, mw = writes(c), writes(m)
for k in sorted(set(cw) | set(mw)):
    x, y = cw.get(k, []), mw.get(k, []); q = min(len(x), len(y)); d = next((i for i in range(q) if x[i][1:] != y[i][1:]), None)
    lag = [a[0] - b[0] for a, b in zip(x[:d], y[:d])] or [0]
    print(f'writes {k}: {len(x)} / {len(y)},', 'all equal in order' if d is None else f'first difference at {d}: core {x[d]} MAME {y[d]}', f'frames apart {min(lag)} to {max(lag)}')
