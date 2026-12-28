#!/usr/bin/env python3
"""compare_run.py <mame folder> <simulation prefix>: pictures, memory and the
writes to the sound chips, latch and sound code of a run with rate=1."""
import glob, os, re, sys
import numpy as np
cap, sim = sys.argv[1:3]
n = same = ns = 0; bad = []; mem = []
for f in sorted(glob.glob(cap + '/f*.pix')):
    k = int(re.search(r'f(\d+)\.pix', f)[1]); g = f'{sim}_{k:05d}.rgb'
    if not os.path.exists(g): continue
    a = np.fromfile(f, np.uint8).reshape(-1, 4)[:, 2::-1]; b = np.fromfile(g, np.uint8).reshape(-1, 3)
    d = int((a != b).any(1).sum()); n += 1; same += d == 0
    if d: bad.append((k, d))
    r = f[:-3] + 'ram'
    if os.path.exists(r) and os.path.exists(g[:-3] + 'ram'):
        x, y = (np.fromfile(q, np.uint8) for q in (r, g[:-3] + 'ram')); x[0xd04] &= 0xbd; y[0xd04] &= 0xbd     # NMI and bit 6 change all the time
        x[0x7e0:0x800] = y[0x7e0:0x800] = 0; x[0xca] = y[0xca] = 0                         # stack; a counter of the main loop
        e = int((x != y).sum()); ns += e == 0
        if e: mem.append((k, e))
print(f'{same} of {n} pictures equal' + (f', {ns} memory dumps equal' if ns or mem else ''))
if bad: print('  pictures that differ (number, dots):', bad[:12])
if mem: print('  memory that differs (number, bytes):', mem[:12])
def writes(f):
    r = {}; last = ''
    for l in open(f):
        t = l.split()
        if len(t) != 3 or t[1] == 'read': continue
        if t[1] == 'snd':                                      # the main loop repeats the same value all the time
            if t[2] == last: continue
            last = t[2]
        r.setdefault(re.sub('_.*|[0-9]$', '', t[1]) + ('' if '_' not in t[1] else ''), []).append((float(t[0]), t[1] + ' ' + t[2]))
    return r
A, B = writes(cap + '/writes.log'), writes(sim + '.log')
for r in sorted(set(A) | set(B)):
    a, b = A.get(r, []), B.get(r, []); m = min(len(a), len(b)); s = next((i for i in range(m) if a[i][1] != b[i][1]), m)
    dt = max((abs(a[i][0] - b[i][0]) for i in range(s)), default=0)
    print(f'  {r}: first {s} of {m} writes equal, at most {dt*1000:.2f} ms apart')
