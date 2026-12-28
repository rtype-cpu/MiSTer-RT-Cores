#!/usr/bin/env python3
"""compare.py mame_prefix core_prefix [max_shift]: pictures and register writes, MAME timing (l280=1).
MAME leaves out the first and the last line, so those two aren't compared."""
import sys, glob, re
import numpy as np
m, s = sys.argv[1:3]
def raw(f): return np.frombuffer(open(f, 'rb').read()[:256*256*4], np.uint8).reshape(256, 256, 4)[:, :, 2::-1]
def ppm(f):
    d = open(f, 'rb').read(); return np.frombuffer(d[-256*256*3:], np.uint8).reshape(256, 256, 3)
M = {int(re.search(r'_(\d+)\.raw', f)[1]): raw(f) for f in glob.glob(m + '_*.raw')}
S = {int(re.search(r'_(\d+)\.ppm', f)[1]): ppm(f) for f in glob.glob(s + '_*.ppm')}
if not M or not S: sys.exit('no pictures')
def diff(a, b): return int((a[1:255] != b[1:255]).any(axis=2).sum())
for sh in (-2, -1, 0, 1, 2):
    k = sorted(f for f in M if f + sh in S)
    if not k: continue
    d = [diff(M[f], S[f + sh]) for f in k]
    print(f'shift {sh:+d}: {sum(x == 0 for x in d)}/{len(d)} exact, worst {max(d)}', [f'{f}:{x}' for f, x in zip(k, d) if x][:8])
def wr(p): return [l.split() for l in open(p + '.wr')]
a, b = wr(m), wr(s)
n = 0
while n < min(len(a), len(b)) and a[n][1:] == b[n][1:]: n += 1
dt = [int(y[0]) - int(x[0]) for x, y in zip(a[:n], b[:n])]
print(f'writes: {n} the same of {len(a)} / {len(b)}; frame offsets {min(dt, default=0)}..{max(dt, default=0)}', '' if n == min(len(a), len(b)) else f'first difference {a[n]} {b[n]}')
