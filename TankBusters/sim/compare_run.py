#!/usr/bin/env python3
"""compare_run.py <mame folder> <simulation prefix> [turned]: pictures, memory and the
writes to the sound chips, latch and sound code of a run with rate=1."""
import glob, os, re, sys
import numpy as np
cap, sim = sys.argv[1:3]
n = same = ns = turned = 0; bad = []; mem = []
for f in sorted(glob.glob(cap + '/f*.pix')):
    k = int(re.search(r'f(\d+)\.pix', f)[1]); g = f'{sim}_{k:05d}.rgb'
    if not os.path.exists(g): continue
    a = np.fromfile(f, np.uint8).reshape(-1, 4)[:, 2::-1]; b = np.fromfile(g, np.uint8).reshape(-1, 3)
    h = g[:-3] + 'ram'
    if os.path.exists(h) and open(h, 'rb').read()[0x2108] & 1 and len(sys.argv) > 3: b = b[::-1]; turned += 1      # MAME leaves the picture upright
    d = int((a != b).any(1).sum()); n += 1; same += d == 0
    if d: bad.append((k, d))
    r = f[:-3] + 'ram'
    if os.path.exists(r) and os.path.exists(g[:-3] + 'ram'):
        x, y = (np.fromfile(q, np.uint8) for q in (r, g[:-3] + 'ram')); x[0x2103:0x2105] = y[0x2103:0x2105] = 0
        x[0x2102] &= 1; y[0x2102] &= 1      # the board has one bit there
        for i in (0x1B82, 0x1B83, 0x210A): x[i] = y[i] = 0      # F282, F283, E007: only say whether the interrupt program is through at the moment of saving
        x[0x20C0:0x2100] = y[0x20C0:0x2100] = 0      # stack: what is left there depends on the exact moment
        e = int((x != y).sum()); ns += e == 0
        if e: mem.append((k, e))
print(f'{same} of {n} pictures equal' + (f' ({turned} of them turned by the board for player 2)' if turned else '') + (f', {ns} memory dumps equal' if ns or mem else ''))
if bad: print('  pictures that differ (number, dots):', bad[:12])
if mem: print('  memory that differs (number, bytes):', mem[:12])
def writes(f):
    r = {}
    for l in open(f):
        t = l.split()
        if len(t) < 3: continue
        r.setdefault(re.sub('_.*|[0-9]$', '', t[1]) + ('' if '_' not in t[1] else ''), []).append((float(t[0]), t[1] + ' ' + t[2]))
    return r
A, B = writes(cap + '/writes.log'), writes(sim + '.log')
for r in sorted(set(A) | set(B)):
    a, b = A.get(r, []), B.get(r, []); m = min(len(a), len(b)); s = next((i for i in range(m) if a[i][1] != b[i][1]), m)
    dt = max((abs(a[i][0] - b[i][0]) for i in range(s)), default=0)
    print(f'  {r}: first {s} of {m} writes equal, at most {dt*1000:.2f} ms apart')
