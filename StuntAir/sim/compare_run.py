#!/usr/bin/env python3
"""compare_run.py <ROM image> <mame folder> <simulation prefix>: pictures, memory and writes of a run."""
import glob, os, re, sys
import numpy as np
from model import Model
image, cap, sim = sys.argv[1:4]; M = Model(image)
# The stacks are apart: they keep registers that the program has not set yet and flags of waiting loops.
AREA = {'work': (0, 0x7E0), 'stack': (0x7E0, 0x800), 'colour': (0x800, 0xC00), 'back': (0x1000, 0x1400), 'sprites': (0x1800, 0x2000), 'text': (0x2000, 0x2400), 'sound': (0x2400, 0x27E0), 'sound stack': (0x27E0, 0x2800), 'registers': (0x2800, 0x2802)}
n = same = mc = mm = full = 0; bad = []; mem = []; eq = dict.fromkeys(AREA, 0)
for f in sorted(glob.glob(cap + '/f*.pix')):
    k = int(re.search(r'f(\d+)\.pix', f)[1]); g = f'{sim}_{k:05d}.rgb'
    if not os.path.exists(g): continue
    a = np.fromfile(f, np.uint8).reshape(224, 256, 4)[..., 2::-1]; b = np.fromfile(g, np.uint8).reshape(224, 256, 3)
    x, y = (np.fromfile(q, np.uint8) for q in (f[:-3] + 'ram', g[:-3] + 'ram'))
    d = int((a != b).any(2).sum()); n += 1; same += d == 0
    mm += (M.pal[M.draw(x)] == a).all(); mc += (M.pal[M.draw(y)] == b).all()
    if d: bad.append((k, d))
    w = [q for q, (s, e) in AREA.items() if (x[s:e] != y[s:e]).any()]; full += not [q for q in w if 'stack' not in q]
    for q in AREA: eq[q] += q not in w
    if [q for q in w if 'stack' not in q]: e = np.flatnonzero(x != y); e = e[(e % 0x800 < 0x400) | (e < 0x800) | (e >= 0x1800)]; mem.append((k, len(e), ' '.join(f'{q:04X}' for q in e[:4])))
print(f'{same} of {n} pictures equal; model from memory: MAME {mm}, core {mc}; memory: {full} of {n} dumps equal outside the stacks, by area {eq}')
if bad: print('  pictures that differ (number, dots):', bad[:12])
if mem: print('  memory that differs (number, bytes, first ones):', mem[:6])
def writes(f):
    r = {}
    for l in open(f):
        t = l.split()
        if len(t) < 3: break        # a run that is still going
        r.setdefault(re.sub('_.*|[0-9]$', '', t[1]) if t[1][:2] != 'ay' else t[1][:3], []).append((float(t[0]), t[1] + ' ' + t[2]))
    return r
A, B = writes(cap + '/writes.log'), writes(sim + '.log')
for r in sorted(set(A) | set(B)):
    a, b = A.get(r, []), B.get(r, []); m = min(len(a), len(b)); s = next((i for i in range(m) if a[i][1] != b[i][1]), m)
    dt = [(b[i][0] - a[i][0]) * 1000 for i in range(s)] or [0]
    print(f'  {r}: first {s} of {m} writes equal ({len(a)} and {len(b)}), core later by {min(dt):.4f} to {max(dt):.4f} ms')
