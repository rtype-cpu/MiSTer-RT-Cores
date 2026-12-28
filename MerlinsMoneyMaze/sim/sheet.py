#!/usr/bin/env python3
"""sheet.py <prefix> out.png first step count : pictures of a run side by side (MAME or tb)"""
import sys; import numpy as np; from PIL import Image
p, o, a, s, n = sys.argv[1], sys.argv[2], *map(int, sys.argv[3:6]); ix = np.loadtxt(p + '.idx', int)
if p.endswith('m'): r = np.memmap(p + '.raw', '<u4', 'r').reshape(-1, 224, 256); g = lambda k: np.stack([r[k] >> 16 & 255, r[k] >> 8 & 255, r[k] & 255], -1).astype(np.uint8)
else:
    r = np.memmap(p + '.raw', np.uint8, 'r').reshape(-1, 224, 256); f = lambda b: 33*(b&1) + 71*(b>>1&1) + 151*(b>>2&1); g = lambda k: np.stack([f(r[k]), f(r[k] >> 3), f((r[k] >> 6) << 1)], -1).astype(np.uint8)
t = [np.pad(np.rot90(g(ix[min(a + s * i, len(ix) - 1)]), -1), ((0, 6), (0, 6), (0, 0)), constant_values=90) for i in range(n)]; c = 8
while len(t) % c: t.append(np.zeros_like(t[0]))
Image.fromarray(np.vstack([np.hstack(t[i:i + c]) for i in range(0, len(t), c)])).save(o)
