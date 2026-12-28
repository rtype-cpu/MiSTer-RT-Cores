#!/usr/bin/env python3
"""compare_flip.py <run> <the same run with flip=1>    the picture must be turned by exactly 180 degrees and the program must not notice"""
import glob, os, sys
import numpy as np
a, b = sys.argv[1:3]; n = turned = same = ram = 0
ppm = lambda p: np.frombuffer(open(p, 'rb').read()[-256 * 224 * 3:], np.uint8).reshape(-1, 3)
for p in sorted(glob.glob(a + '/f*.ppm')):
    q = f'{b}/{os.path.basename(p)}'
    if not os.path.exists(q): continue
    x, y = ppm(p), ppm(q); n += 1; turned += (x == y[::-1]).all(); same += (x == y).all()
    ram += open(p[:-4] + '_ram.bin', 'rb').read() == open(q[:-4] + '_ram.bin', 'rb').read()
    if not (x == y[::-1]).all(): print('  ' + os.path.basename(p), (x != y[::-1]).any(1).sum(), 'dots differ')
print(f'{n} pictures, {turned} turned exactly, {same} not turned at all; {ram} memory dumps equal')
A, B = ([l for l in open(d + '/writes.txt') if len(l.split()) == 5] for d in (a, b)); m = min(len(A), len(B)) - 50
i = next((i for i in range(m) if A[i] != B[i]), m)
print(f'writes and collision reads: {m} compared, equal up to number {i}' + ('' if i == m else ': ' + A[i].strip() + ' / ' + B[i].strip()))