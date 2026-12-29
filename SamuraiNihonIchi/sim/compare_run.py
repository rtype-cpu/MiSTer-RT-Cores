#!/usr/bin/env python3
"""compare_run.py <capture folder> <simulation prefix> [-v]

Whole game, core against MAME. Each saved MAME picture is looked up among the core's
pictures of the 13 frames around it: is one of them equal dot for dot, and is one of the
memory dumps equal? Then the writes to the sound chip, the sound commands and the
converters, in order."""
import glob, os, re, sys
import numpy as np
cap, sim = sys.argv[1:3]; verbose = '-v' in sys.argv
def ppm(f):
    b = open(f, 'rb').read(); return np.frombuffer(b[b.index(b'255\n') + 4:], np.uint8).reshape(224, 256, 3)
def mame(f): return np.frombuffer(open(f, 'rb').read(), np.uint8).reshape(224, 256, 4)[:, :, 2::-1]
P = {int(f[-9:-4]): f for f in glob.glob(sim + '_*.ppm')}; S = {int(f[-9:-4]): f for f in glob.glob(sim + '_*.ram')}
n = same = mem = 0; off = {}; bad = []; blank = 0
for f in sorted(glob.glob(cap + '/f*_pix.bin')):
    k = int(re.search(r'f(\d+)_pix', f)[1]); near = sorted((j for j in P if abs(j - k) <= 7), key=lambda j: abs(j - k - 1))
    if len(near) < 12: continue
    m = mame(f); n += 1; blank += len(np.unique(m.reshape(-1, 3), axis=0)) == 1
    best = min(((int((ppm(P[j]) != m).any(2).sum()), i, j) for i, j in enumerate(near)))
    r = open(f.replace('_pix', '_ram'), 'rb').read(); d = min(sum(x != y for x, y in zip(r[0x1000:0x1480] + r[0x1800:0x2080], q[0x1000:0x1480] + q[0x1800:0x2080])) for q in (open(S[j], 'rb').read() for j in S if abs(j - k) <= 7))
    mem += d == 0
    if best[0] == 0: same += 1; off[best[2] - k] = off.get(best[2] - k, 0) + 1
    else: bad.append((k, best[0], best[2], d))
print(f'{same} of {n} pictures equal ({blank} of them one colour), picture memory equal in {mem}, frames apart: {off}')
if verbose or len(bad) <= 6:
    for b in bad: print('  frame %d: %d dots differ from the nearest (%d), %d bytes of picture memory' % b)
else: print('  not equal:', ' '.join('%d(%d)' % b[:2] for b in bad))
def log(f):
    r = {}
    for l in open(f):
        t = l.split()
        if len(t) == 3: r.setdefault('AY' if t[1][:2] == 'ay' else t[1], []).append(t[1] + t[2])
    return r
def order(a, b):                                              # equal and in order, picking up again after a difference
    p = q = eq = 0; places = []
    while p < len(a) and q < len(b):
        if a[p] == b[q]: p += 1; q += 1; eq += 1; continue
        hit = next(((d, t - d) for t in range(1, 400) for d in range(t + 1) if len(a[p + d:p + d + 24]) > 5 and a[p + d:p + d + 24] == b[q + t - d:q + t - d + 24]), None)
        places.append(p)
        if not hit: break
        p += hit[0]; q += hit[1]
    return eq, places
A, B = log(cap + '/writes.txt'), log(sim + '.log'); out = []
for r in sorted(set(A) | set(B)):
    a, b = A.get(r, []), B.get(r, []); m = min(len(a), len(b)); eq, pl = order(a, b)
    out.append(f'{r} {eq}/{m} (MAME {len(a)}, core {len(b)})' + (f' other at {len(pl)} places from {pl[0]}' if pl else ''))
print('  sound equal and in the same order: ' + ', '.join(out))
