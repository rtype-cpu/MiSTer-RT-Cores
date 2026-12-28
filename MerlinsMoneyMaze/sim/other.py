#!/usr/bin/env python3
"""other.py <tb prefix> <mame prefix> <offset> <frame> ... : where a picture differs that compare.py calls "other" """
import sys, numpy as np
A, B, o = sys.argv[1], sys.argv[2], int(sys.argv[3])
pal = np.array([sum(c << s for c, s in zip((33*(i&1)+71*(i>>1&1)+151*(i>>2&1), 33*(i>>3&1)+71*(i>>4&1)+151*(i>>5&1), 71*(i>>6&1)+151*(i>>7&1)), (16, 8, 0))) for i in range(256)], np.uint32)
a = np.memmap(A + '.raw', np.uint8, 'r').reshape(-1, 224, 256); b = np.memmap(B + '.raw', '<u4', 'r').reshape(-1, 224, 256); ia, ib = (np.loadtxt(p + '.idx', int) for p in (A, B))
for i in map(int, sys.argv[4:]):
    x = pal[a[ia[i]]]; q = [b[ib[i + o + k]] & 0xffffff for k in (-2, -1, 0, 1, 2)]
    d = (x != q[1]) & (x != q[2]) & (x != q[3]); y, h = np.nonzero(d)
    print(f'{i}: {d.sum()} dots, lines {y.min() + 16}-{y.max() + 16}, dots {h.min()}-{h.max()}; core shows', *(f'{v:06x}:{c}' for v, c in zip(*np.unique(x[d], return_counts=True))), '| MAME before', *(f'{v:06x}:{c}' for v, c in zip(*np.unique(q[1][d], return_counts=True))), '| now', *(f'{v:06x}:{c}' for v, c in zip(*np.unique(q[2][d], return_counts=True))), '| after', *(f'{v:06x}:{c}' for v, c in zip(*np.unique(q[3][d], return_counts=True))))
