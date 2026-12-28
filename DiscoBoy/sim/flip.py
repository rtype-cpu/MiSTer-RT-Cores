#!/usr/bin/env python3
"""flip.py <run> <the same run with flip=1> : is every picture the other one turned by 180 degrees?"""
import sys, gzip
import numpy as np
def load(p):
    f = gzip.open(p + '.raw.gz'); o = []
    while len(d := f.read(384 * 240 * 4)) == 384 * 240 * 4: o.append(np.frombuffer(d, '<u4').reshape(240, 384) & 0xF0F0F0)
    return [o[i] for i in np.loadtxt(p + '.idx', int)]
a, b = load(sys.argv[1]), load(sys.argv[2]); n = min(len(a), len(b)); e = [bool((x == y[::-1, ::-1]).all()) for x, y in zip(a, b)]
d = [int((a[i] != b[i][::-1, ::-1]).sum()) for i in range(1, n) if not e[i]]
print(f'flip: {sum(e[1:])} of {n - 1} pictures are the same, turned by 180 degrees; most different pixels in the others {max(d, default=0)}, middle {int(np.median(d)) if d else 0}')
