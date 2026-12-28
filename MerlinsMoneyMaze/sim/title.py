#!/usr/bin/env python3
"""title.py <tb prefix> <mame prefix> <out.png> : when the title is red and when yellow (no credit)"""
import sys, numpy as np; from PIL import Image
pal = np.array([sum(c << s for c, s in zip((33*(i&1)+71*(i>>1&1)+151*(i>>2&1), 33*(i>>3&1)+71*(i>>4&1)+151*(i>>5&1), 71*(i>>6&1)+151*(i>>7&1)), (16, 8, 0))) for i in range(256)], np.uint32)
im = {}
for name, p, core in (('core', sys.argv[1], 1), ('MAME', sys.argv[2], 0)):
    r = np.memmap(p + '.raw', np.uint8 if core else '<u4', 'r').reshape(-1, 224, 256); ix = np.loadtxt(p + '.idx', int); last = None; out = []; seen = {}
    pic = lambda k: pal[r[k]] if core else r[k] & 0xffffff
    def kind(k):
        q = pic(k); red, yel, org = (int((q == c).sum()) for c in (0xff0000, 0xffff00, 0xde6847))
        blue = int((q == 0x00b8de).sum())
        return 'red title' if red > 5000 and blue > 1500 else 'yellow title' if org > 2500 and yel > 5000 else 'else'
    memo = {}
    for f, k in enumerate(ix):
        if k not in memo: memo[k] = kind(k)
        if memo[k] != last: out.append((f, memo[k])); last = memo[k]; seen.setdefault(last, k)
    out.append((len(ix), 'end')); runs = [(a, n, b - a) for (a, n), (b, _) in zip(out, out[1:])]
    show = [r for r in runs if r[1] == 'else' or r[2] > 12]; short = [r for r in runs if r[1] != 'else' and r[2] <= 12]
    from collections import Counter
    print(name, len(ix), 'pictures; red', sum(r[2] for r in runs if r[1] == 'red title'), 'yellow', sum(r[2] for r in runs if r[1] == 'yellow title'), '; lengths', dict(Counter((r[1], r[2]) for r in runs if r[1] != 'else')))
    print('  other or long:', [(a, n, c) for a, n, c in show][:40])
    for n in ('red title', 'yellow title'):
        if n in seen:
            k = ix[[a for a, m, c in runs if m == n and c > 2][-1] + 1]; q = pic(k); im[name, n] = q; print(' ', n, *(f'{v:06x}:{c}' for v, c in zip(*np.unique(q, return_counts=True))))
Image.fromarray(np.hstack([np.rot90(np.stack([q >> 16 & 255, q >> 8 & 255, q & 255], -1).astype(np.uint8), -1) for q in im.values()])).save(sys.argv[3])
