#!/usr/bin/env python3
"""raster.py <simulation prefix>: from a run with every=1 ram=1. Every dot of a picture must be what the
memory held at the previous or at this blanking, unless it changed twice in between."""
import glob, sys
import numpy as np
def draw(m, fl):
    b = m[-1]; o = np.arange(0x400, 0x2000); o = 0x1fff - (o - 0x400) if fl else o
    return np.repeat(m[0x4000 + b * 0x2000 + o] >> 5, 8) * np.unpackbits(m[b * 0x2000 + o], bitorder='little' if fl else 'big')
n = [0, 0]; ch = [0, 0]; bad = [0, 0]; pic = [0, 0]
ks = sorted(int(f[-9:-4]) for f in glob.glob(sys.argv[1] + '_*.rgb'))
for k in ks:
    if k - 1 not in ks: continue
    a, b = (np.fromfile(f'{sys.argv[1]}_{j:05d}.ram', np.uint8) for j in (k - 1, k))
    p = np.fromfile(f'{sys.argv[1]}_{k:05d}.rgb', np.uint8).reshape(-1, 3) >> 7; p = p[:, 0] * 4 + p[:, 1] * 2 + p[:, 2]
    D = [(draw(a, f), draw(b, f)) for f in (0, 1)]; f = int((p != D[1][1]).sum() < (p != D[0][1]).sum())
    x = int(((p != D[f][0]) & (p != D[f][1])).sum()); n[f] += 1; ch[f] += (p != D[f][1]).any(); bad[f] += x; pic[f] += x > 0
for f in (0, 1): print(('upright', 'turned')[f], n[f], 'pictures,', ch[f], 'changed while shown; dots that match neither memory:', bad[f], 'in', pic[f])
