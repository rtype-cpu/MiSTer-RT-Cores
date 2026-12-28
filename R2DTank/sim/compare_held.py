#!/usr/bin/env python3
"""compare_held.py <out folder>: the core with its coin pulse, coin buttons held 0.1, 0.5 and
2 s (held) against 0.1 s each time (short). A longer press must change nothing but the time."""
import glob, os, sys
import numpy as np
o = sys.argv[1]
def credits(n):
    r = []
    for f in sorted(glob.glob(f'{o}/{n}_*.ram')):
        m = np.fromfile(f, np.uint8); v = (int(m[0x17]), bytes(m[0x8000:0x8008]).hex())
        if not r or r[-1][1:] != v: r.append((int(f[-9:-4]), *v))
    return r
print('picture, credits, coin counters (battery memory) at every change')
for n in ('short', 'held'):
    print(n + ':'); [print('  ', *t) for t in credits(n)]
