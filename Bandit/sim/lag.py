#!/usr/bin/env python3
"""lag.py <run dir> : for each picture of the core, is there an equal one in MAME up to 40 frames before or after? By 100 frames.
Two numbers: all dots with colours, and the best share of equal dots."""
import sys, gzip, numpy as np
d = sys.argv[1]; Z = 256 * 240 * 4; S = int(sys.argv[2]) if len(sys.argv) > 2 else 10
def L(p):
    f = gzip.open(d + '/' + p + '.raw.gz'); o = []
    while len(q := f.read(Z)) == Z: o.append(np.frombuffer(q, '<u4').reshape(240, 256) & 0xffffff)
    return o, [int(x) for x in open(d + '/' + p + '.idx')]
a, ia = L('t'); b, ib = L('m'); r = {}; best = []
for f in range(S, min(len(ia), len(ib)) - 41, S):
    x = a[ia[f]]; c = sorted({ib[g] for g in range(max(0, f - 40), f + 41)}); v = [float((x == b[k]).mean()) for k in c]; m = max(v); r.setdefault(f // 100, []).append(m); best.append((f, c[v.index(m)]))
print(d, 'equal picture found / looked at, mean and lowest best share of dots per 100 frames')
print(' '.join(f'{k}00:{sum(q == 1 for q in v)}/{len(v)},{np.mean(v):.3f},{min(v):.3f}' for k, v in r.items()))
from PIL import Image
g = lambda q: np.rot90(np.stack([q >> 16 & 255, q >> 8 & 255, q & 255], -1).astype(np.uint8), -1)
pk = best[len(best) // 8::max(1, len(best) // 8)][:8]
Image.fromarray(np.vstack([np.hstack([g(a[ia[f]]) for f, k in pk]), np.hstack([g(b[k]) for f, k in pk])])).point(lambda v: min(255, v * 2)).save(d + '/lag.png')
