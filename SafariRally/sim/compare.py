#!/usr/bin/env python3
"""Compares a run of tb_mame with a run of MAME (mame_run.lua).

    compare.py <tb prefix> <mame prefix> [picture of the first difference.png]

Bus writes: address and data of every write, in order, and how far apart in CPU
clocks. Pictures: every pixel of every picture. Ends with status 1 on a difference."""
import sys
import numpy as np
T = np.dtype([('t', '<u4'), ('a', '<u2'), ('d', 'u1'), ('x', 'u1')])
a, b = [np.fromfile(p + '.wr', T) for p in sys.argv[1:3]]
n = min(len(a), len(b))
bad = np.nonzero((a['a'][:n] != b['a'][:n]) | (a['d'][:n] != b['d'][:n]))[0]
dt = a['t'][:n].astype(np.int64) - b['t'][:n].astype(np.int64)
print(f'writes: core {len(a)}, MAME {len(b)}, compared {n}, different {len(bad)}, core minus MAME {dt.min()} to {dt.max()} clocks')
if len(bad):
    i = bad[0]
    for k in range(max(0, i - 3), min(n, i + 5)): print('  ', k, [f'{int(q["t"][k])} {int(q["a"][k]):04x} {int(q["d"][k]):02x}' for q in (a, b)])
for name, lo, hi in (('memory', 0x2000, 0x27ff), ('bank', 0x2800, 0x2bff), ('scroll', 0x2c00, 0x2fff), ('sound', 0x3000, 0x33ff), ('3400', 0x3400, 0x37ff)):
    print(f'  {name}: {int(((b["a"][:n] >= lo) & (b["a"][:n] <= hi)).sum())}', end='')
o = np.unique(b['a'][(b['a'] > 0x37ff) | (b['a'] < 0x2000)]); print('  elsewhere:', [hex(x) for x in o])
p, q = [np.memmap(x + '.pic', np.uint8, 'r').reshape(-1, 208, 128) for x in sys.argv[1:3]]
m = min(len(p), len(q))
best = None
for off in (0, 1, -1, 2, -2):
    r = [(i, i + off) for i in range(m) if 0 <= i + off < m]
    d = [i for i, j in r if not np.array_equal(p[i], q[j])]
    if best is None or len(d) < len(best[1]): best = (off, d, len(r))
    if not d: break
off, d, k = best
distinct = 1 + sum(not np.array_equal(q[i], q[i - 1]) for i in range(1, m))
print(f'pictures: compared {k}, changes in MAME {distinct - 1}, different {len(d)}, offset {off}', d[:10])
if d and len(sys.argv) > 3:
    from PIL import Image
    def im(z):
        c = np.stack([z >> 4, z & 15], 2).reshape(208, 256); return np.stack([(c >> s & 1) * 255 for s in (2, 1, 0)], 2).astype(np.uint8)
    x, y = im(p[d[0]]), im(q[d[0] + off]); Image.fromarray(np.vstack([x, y, np.where(x != y, 255, 0).astype(np.uint8)])).save(sys.argv[3])
short = abs(len(a) - len(b)) > 0.01 * n + 3000
if short: print('LENGTHS DIFFER')
sys.exit(bool(len(bad) or d or short))
