#!/usr/bin/env python3
"""compare.py <tb prefix> <mame prefix> [picture.png] : numbers of one run.

MAME draws the whole picture at once at the end of the frame, the board draws it
line by line. Where the program writes meanwhile, the board can show the old byte.
A pixel is "explained" when it is the one of this MAME picture, or when its video
byte was written during this picture. All others count as wrong."""
import sys, os
import numpy as np
A, B = sys.argv[1:3]; M = 10240
ma, mb = (np.fromfile(p + '.ram', np.uint8).reshape(-1, M) for p in (A, B))
n = min(len(ma), len(mb)); H = os.path.getsize(B + '.raw') // 4 // 256 // len(mb); Y0 = 8 if H == 240 else 16
pa = np.memmap(A + '.px', np.uint8, 'r').reshape(-1, H, 256); pb = np.memmap(B + '.raw', '<u4', 'r').reshape(-1, H, 256); wr = np.fromfile(A + '.wr', np.uint8).reshape(-1, 1024)
eq = lambda d: sum((ma[i] == mb[i + d]).all() for i in range(max(0, -d), min(n, len(mb) - d), max(1, n // 400)))
off = max(range(-3, 4), key=lambda d: (eq(d), -abs(d)))
idx = [i for i in range(2, len(ma)) if 1 <= i + off < len(mb)]
same = mid = odd = 0; diff = np.zeros(2048, int); wrong = []; wpx = 0; r1 = []; r2 = []
for i in idx:
    j = i + off
    if not (ma[i, :2048] == mb[j, :2048]).all(): r1.append(i); diff += ma[i, :2048] != mb[j, :2048]
    if not (ma[i, 2048:] == mb[j, 2048:]).all(): r2.append(i)
    b = pb[j]; b = ((b >> 23 & 1) | (b >> 15 & 1) << 1 | (b >> 7 & 1) << 2).astype(np.uint8)
    d = pa[i] != b
    if not d.any(): same += 1; continue
    w = np.unpackbits(wr[i], bitorder='little').reshape(32, 256).T[Y0:Y0 + H]     # y, x / 8
    q = d & ~np.repeat(w, 8, 1).astype(bool)
    if q.any(): wrong.append((i, int(q.sum())))
    else:
        mid += 1; o = pb[j - 1]; o = ((o >> 23 & 1) | (o >> 15 & 1) << 1 | (o >> 7 & 1) << 2).astype(np.uint8); odd += bool((d & (pa[i] != o)).any())
print(f'pictures {len(idx)}, offset {off}: equal {same}, equal but for bytes written meanwhile {mid} (in {odd} of these a pixel is neither the old nor the new one), wrong {len(wrong)} {wrong[:5]}')
print(f'  work memory equal in {len(idx) - len(r1)}, first different {r1[:3]} at {' '.join(f'{0x1800 + a:04x}' for a in np.flatnonzero(diff)[:12])}; video memory equal in {len(idx) - len(r2)}, first different {r2[:3]}; distinct pictures {len(set(hash(mb[i + off, 2048:].tobytes()) for i in idx))}')
def outs(p): return [(int(t[0]), t[2] + ' ' + t[3]) for t in map(str.split, open(p + '.log')) if t[1] == 'io']
a, b = outs(A), outs(B); m = min(len(a), len(b)); s = next((i for i in range(m) if a[i][1] != b[i][1]), m)
dt = [a[i][0] - b[i][0] for i in range(s)]
print(f'  outputs: first {s} of {m} equal (tb {len(a)}, mame {len(b)}), time difference {min(dt, default=0)} to {max(dt, default=0)} clocks')
if len(sys.argv) > 3:
    from PIL import Image
    pick = [idx[len(idx) * k // 8] for k in range(1, 8)] + [wrong[0][0] if wrong else idx[-1]]
    f = lambda q: np.rot90(np.stack([(q & 1) * 255, (q >> 1 & 1) * 255, (q >> 2 & 1) * 255], -1).astype(np.uint8), 1)
    g = lambda b: ((b >> 23 & 1) | (b >> 15 & 1) << 1 | (b >> 7 & 1) << 2).astype(np.uint8)
    Image.fromarray(np.vstack([np.hstack([f(pa[i]) for i in pick]), np.hstack([f(g(pb[i + off])) for i in pick])])).save(sys.argv[3])
