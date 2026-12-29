#!/usr/bin/env python3
"""compare.py dir [mame_prefix tb_prefix] : pictures, RAM and register writes of a MAME run and a simulation run"""
import sys, numpy as np, os, collections
d = sys.argv[1]; m, t = (sys.argv[2:4] + ['m', 't'])[:2] if len(sys.argv) > 3 else ('m', 't')
def pics(p):
    idx = [int(x) for x in open(f'{d}/{p}.idx').read().split('\n')[:-1]]
    n = os.path.getsize(f'{d}/{p}.raw') // (256*224*4)
    raw = np.memmap(f'{d}/{p}.raw', np.uint32, 'r', shape=(n, 224, 256))
    return [i for i in idx if i < n], raw
mi, mr = pics(m); ti, tr = pics(t)
N = min(len(mi), len(ti)); L = 0x8a0
ma = open(f'{d}/{m}.ram', 'rb').read(); ta = open(f'{d}/{t}.ram', 'rb').read(); N = min(N, len(ta)//L, len(ma)//L)
same = near = 0; bad = []; ramsame = sprsame = 0
hm = {}
def h(raw, i, c):
    if i not in c: c[i] = hash((raw[i] & 0xffffff).tobytes())
    return c[i]
cm, ct = {}, {}
for f in range(N):
    a = h(tr, ti[f], ct)
    if a == h(mr, mi[f], cm): same += 1
    elif any(a == h(mr, mi[g], cm) for g in range(max(0, f-3), min(len(mi), f+4))): near += 1
    else: bad.append(f)
    ramsame += ma[f*L:f*L+0x800] == ta[f*L:f*L+0x800]; sprsame += ma[f*L+0x800:f*L+0x8a0] == ta[f*L+0x800:f*L+0x8a0]
print(f'{d}: {N} frames, same picture {same}, same as a frame up to 3 away {near}, different {len(bad)}; tile RAM same {ramsame}, sprite RAM same {sprsame}')
if bad:
    print(' different:', bad[:12], '...', bad[-3:])
    c = [int(((tr[ti[f]] ^ mr[mi[f]]) & 0xffffff != 0).sum()) for f in bad]
    print(' pixels different: median %d max %d' % (np.median(c), max(c)))
def writes(p, last):
    o = collections.defaultdict(list)
    fr = 0
    for l in open(f'{d}/{p}.log', errors='replace'):
        w = l.split()
        if len(w) < 4: continue
        if w[1] == 'frame': fr += 1; continue
        if fr >= last: break
        if w[1] == 'reg' and w[2] == 'e000': continue
        o[w[1]].append((w[2], w[3], int(w[0])))
    return o
A, B = writes(m, N), writes(t, N)
for k in sorted(set(A) | set(B)):
    a, b = A[k], B[k]; n = min(len(a), len(b)); i = 0
    while i < n and a[i][:2] == b[i][:2]: i += 1
    dt = [y[2]-x[2] for x, y in zip(a[:i], b[:i])]
    print(f' {k}: MAME {len(a)} writes, core {len(b)}, same order for the first {i}' + (f', time difference {min(dt)/18432:.3f} to {max(dt)/18432:.3f} ms' if dt else ''))
