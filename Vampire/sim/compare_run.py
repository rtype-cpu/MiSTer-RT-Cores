#!/usr/bin/env python3
"""compare_run.py <mame folder> <simulation folder>: saved numbers of one run.
screen  picture on the screen     drawn  picture from memory, made at the end of a picture as MAME does
ram     work RAM   slots  blitter lists   layer1/layer0  both pictures
then the order and the times of all writes to the ports and the sound chips"""
import glob, os, re, sys
import numpy as np
M, S = sys.argv[1:3]
R = {}
def add(k, n, d):
    r = R.setdefault(k, [0, 0, []]); r[0] += 1; r[1] += d == 0
    if d: r[2].append((n, d))
for f in sorted(glob.glob(M + '/f*.pix')):
    n = int(re.search(r'f(\d+)\.pix', f)[1]); a = np.fromfile(f, np.uint8)[:229376].reshape(-1, 4)[:, 2::-1]
    for k, e in (('screen', 'rgb'), ('drawn', 'ren')):
        g = f'{S}/f_{n:05d}.{e}'
        if os.path.exists(g): add(k, n, int((a != np.fromfile(g, np.uint8).reshape(-1, 3)).any(1).sum()))
for f in sorted(glob.glob(M + '/f*.ram')):
    n = int(re.search(r'f(\d+)\.ram', f)[1]); g = f'{S}/f_{n:05d}.ram'
    if os.path.exists(g):
        x, y = np.fromfile(f, np.uint8), np.fromfile(g, np.uint8)
        for k, a, b in (('ram', 0, 0x2000), ('slots', 0x2000, 0x3000), ('layer1', 0x3000, 0x13000), ('layer0', 0x13000, 0x23000), ('flags', 0x23000, 0x23001)):
            add(k, n, int((x[a:b] != y[a:b]).sum()))
for k, (n, s, bad) in R.items():
    print(f'{k}: {s} of {n} equal' + (f', differ (frame, count): {bad[:6]} most {max(b[1] for b in bad)}' if bad else ''))
def writes(f):
    r = {}
    for l in open(f):
        t = l.split()
        if t[1] == 'frame': continue
        r.setdefault({'mF': 'main ports', 'mA': 'blits', 'mB': 'blits'}.get(t[1][0] + t[1][-1], 'command' if t[1] == 'm7F4' else 'main ports' if t[1][0] == 'm' else 'ay' if t[1] in ('sA000', 'sA001') else 'timer' if t[1] in ('sA008', 'sA009', 'sA00B') else 'sound other'), []).append((float(t[0]), t[1] + t[2]))
    return r
A, B = writes(M + '/writes.log'), writes(S + '/writes.log')
for r in sorted(set(A) | set(B)):
    a, b = A.get(r, []), B.get(r, []); m = min(len(a), len(b)); s = next((i for i in range(m) if a[i][1] != b[i][1]), m)
    dt = [abs(a[i][0] - b[i][0]) for i in range(s)]
    print(f'{r}: first {s} of {m} equal, at most {max(dt, default=0)*1000:.2f} ms apart' + (f', then at {a[s][0]:.3f} s' if s < m else ''))
