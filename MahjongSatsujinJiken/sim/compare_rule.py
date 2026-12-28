#!/usr/bin/env python3
"""compare_rule.py core_prefix mame_prefix: a run with the core's own timing against MAME, which has another picture rate.
Every picture of the core outside of drawing is looked for in the MAME run, forwards in time."""
import sys, zlib
import numpy as np
c, m = sys.argv[1:3]; S = (int(open(c + '.dim').read()), 512)
def load(p):
    i = np.loadtxt(p + '.idx', int, ndmin=2); r = np.memmap(p + '.raw', '<u4', 'r').reshape((-1,) + S)
    return i, [zlib.crc32((r[k] & 0xffffff).tobytes()) for k in range(len(r))]
(ci, ch), (mi, mh) = load(c), load(m)
where = {}
for f, k in enumerate(mi[:, 0]): where.setdefault(mh[k], []).append(f)
idle = [f for f in range(len(ci)) if not ci[f, 1]]; miss = [f for f in idle if ch[ci[f, 0]] not in where]
print(f'{len(ci)} frames, {len(idle)} outside of drawing, {len(idle) - len(miss)} of them are pictures of the MAME run, {len(miss)} are not', miss[:12])
last = 0; back = 0
for f in idle:
    w = where.get(ch[ci[f, 0]])
    if w:
        n = [x for x in w if x >= last - 3]
        if n: last = n[0]
        else: back += 1
print(f'out of order: {back}; last picture found at MAME frame {last}')
