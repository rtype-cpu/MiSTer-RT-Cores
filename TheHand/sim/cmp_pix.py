#!/usr/bin/env python3
"""cmp_pix.py a.pix b.pix [skip]: counts dots that differ in each frame."""
import sys, numpy as np
def load(p):
    a = np.fromfile(p, '<u4') & 0xFFFFFF
    return a[:len(a) // (288 * 224) * (288 * 224)].reshape(-1, 224, 288)
a, b = load(sys.argv[1]), load(sys.argv[2]); n = min(len(a), len(b))
d = (a[:n] != b[:n]).sum((1, 2)); print(f'{n} frames, {(d == 0).sum()} identical, {int(d.sum())} dots differ of {n*288*224}, worst {[(int(i), int(d[i])) for i in np.argsort(-d)[:6] if d[i]]}')
