#!/usr/bin/env python3
"""steps.py <tb prefix> <mame prefix>: for each picture of the core the nearest equal picture of MAME: list of the changes of the distance"""
import sys, runpy
import numpy as np
W, H = 256, 224
def load(p):
    r = np.memmap(p + '.raw', '<u4', 'r'); r = r[:len(r) // (W * H) * W * H].reshape(-1, H, W); i = [int(l) for l in open(p + '.idx').read().split('\n')[:-1]]
    h = [hash((q & 0xffffff).tobytes()) for q in r]; return [h[k] for k in i if k < len(h)]
a, b = load(sys.argv[1]), load(sys.argv[2]); d = 0; last = None; run = 0; out = []; none = 0
for i, h in enumerate(a):
    c = [j - i for j in range(max(0, i - 200), min(len(b), i + 200)) if b[j] == h]
    k = min(c, key=lambda q: abs(q - d)) if c else None
    if k is None: none += 1
    else: d = k
    if k != last: out.append((i, k)); last = k
print(len(a), 'pictures, without a partner', none, '| from picture, distance:', out[:60])
