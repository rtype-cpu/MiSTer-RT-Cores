#!/usr/bin/env python3
"""Compares the pictures of tb with those of mame_frames.lua, pixel by pixel.

    compare.py <tb prefix> <mame prefix> [side by side picture prefix]

The two runs may start some frames apart, so the offset with the most equal
frames is searched first. Then the frames that differ are listed as ranges.

MAME draws the whole picture at once at the end of the frame, tb draws it dot by
dot. When the program changes the screen meanwhile, tb shows part of the old and
part of the new picture. Such frames are counted as "mid-picture": every pixel is
the one of this MAME frame or of the one before. All others are "unexplained".
Needs numpy, and Pillow for the pictures.
"""
import glob, hashlib, sys
import numpy as np
W, H = 272, 224


def load_tb(prefix):
    r = []
    for f in sorted(glob.glob(prefix + '_[0-9]*.ppm')):
        d = open(f, 'rb').read(); r.append(np.frombuffer(d, np.uint8, W * H * 3, len(d) - W * H * 3).reshape(H, W, 3))
    return r


def load_mame(prefix):
    raw = np.memmap(prefix + '.raw', np.uint8, 'r').reshape(-1, H, W, 4)
    pics = [np.ascontiguousarray(raw[i, :, :, 2::-1]) for i in range(len(raw))]
    return [pics[int(i)] for i in open(prefix + '.idx')]


def main():
    a, b = load_tb(sys.argv[1]), load_mame(sys.argv[2])
    cache = {}
    def h(p):
        if id(p) not in cache: cache[id(p)] = hashlib.md5(p.tobytes()).digest()
        return cache[id(p)]
    ha, hb = [h(p) for p in a], [h(p) for p in b]
    def pairs(d): return [(i, i + d) for i in range(len(a)) if 0 <= i + d < len(b)]
    def equal(d): return sum(ha[i] == hb[j] for i, j in pairs(d))
    score = {d: equal(d) for d in range(-90, 91)}
    off = max(score, key=lambda d: (score[d], -abs(d)))
    p = pairs(off)
    bad = [(i, j) for i, j in p if ha[i] != hb[j]]
    print(f'frames {len(p)}, distinct tb {len(set(ha))} mame {len(set(hb))}, offset {off}, equal {len(p) - len(bad)}, different {len(bad)}')
    mid, rest = [], []
    for i, j in bad:
        ok = j and ((a[i] == b[j]).all(2) | (a[i] == b[j - 1]).all(2)).all()
        (mid if ok else rest).append((i, j))
    print(f'  mid-picture {len(mid)}, unexplained {len(rest)}')
    runs = []
    for i, j in rest:
        n = int(((a[i] != b[j]).any(2) & ((a[i] != b[j - 1]).any(2) if j else True)).sum())
        if runs and runs[-1][1] == i - 1: runs[-1][1] = i; runs[-1][2] = max(runs[-1][2], n)
        else: runs.append([i, i, n])
    for r in runs[:12]: print(f'  tb frames {r[0]}-{r[1]}: up to {r[2]} pixels')
    if len(runs) > 12: print(f'  and {len(runs) - 12} more ranges')
    if len(sys.argv) > 3:
        from PIL import Image
        for n, (i, j) in enumerate([p[len(p) * k // 5] for k in range(1, 5)] + mid[-1:] + rest[-1:]):
            d = np.where((a[i] != b[j]).any(2)[..., None], 255, 0).astype(np.uint8).repeat(3, 2)
            gap = np.full((W, 8, 3), 128, np.uint8)
            Image.fromarray(np.hstack([np.rot90(a[i], -1), gap, np.rot90(b[j], -1), gap, np.rot90(d, -1)])).save(f'{sys.argv[3]}_{n}_f{i}.png')


main()
