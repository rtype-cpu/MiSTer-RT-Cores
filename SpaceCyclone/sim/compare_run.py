#!/usr/bin/env python3
"""compare_run.py <mame folder> <simulation folder>: saved numbers of one run.
pix/rgb  picture on the screen     pix/ren  picture from memory in one go, as MAME draws
ram      work RAM, bitmap, registers     writes.log  sound commands, speech, music"""
import glob, os, re, sys
import numpy as np
M, S = sys.argv[1:3]
def load(f, k): return np.fromfile(f, np.uint8).reshape(-1, k)
R = {'screen': [0, 0, []], 'drawn': [0, 0, []], 'ram without stack': [0, 0, []], 'stack': [0, 0, []]}
def add(k, n, d): R[k][0] += 1; R[k][1] += d == 0; d and R[k][2].append((n, d))
for f in sorted(glob.glob(M + '/f*.pix')):
    n = int(re.search(r'f(\d+)\.pix', f)[1]); a = load(f, 4)[:, 2::-1]
    for k, e in (('screen', 'rgb'), ('drawn', 'ren')):
        g = f'{S}/f_{n:05d}.{e}'
        if os.path.exists(g): add(k, n, int((a[:57344] != load(g, 3)).any(1).sum()))
    r, g = f[:-3] + 'ram', f'{S}/f_{n:05d}.ram'
    if os.path.exists(r) and os.path.exists(g):
        x, y = np.fromfile(r, np.uint8), np.fromfile(g, np.uint8); d = x != y; k = int(d[0x3C0:0x400].sum()); add('stack', n, k); add('ram without stack', n, int(d.sum()) - k)
for k, (n, s, bad) in R.items():
    if n: print(f'{k}: {s} of {n} equal' + (f', at most {max(b[1] for b in bad)} bytes' if bad and k == 'stack' else f', differ (frame, count): {bad[:8]} most {max(b[1] for b in bad)}' if bad else ''))
def writes(f):
    r = {}
    for l in open(f):
        t = l.split(); r.setdefault(t[1], []).append((float(t[0]), t[2]))
    return r
A, B = writes(M + '/writes.log'), writes(S + '/writes.log')
for r in sorted((set(A) | set(B)) - {'coin', 'mint', 'sint'}):
    a, b = A.get(r, []), B.get(r, []); m = min(len(a), len(b)); s = next((i for i in range(m) if a[i][1] != b[i][1]), m)
    dt = [abs(a[i][0] - b[i][0]) for i in range(s)]
    print(f'{r}: first {s} of {m} equal, at most {max(dt, default=0)*1000:.2f} ms apart' + (f', then at {a[s][0]:.3f} s' if s < m else ''))
