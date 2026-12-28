#!/usr/bin/env python3
"""Reads MAME's pictures (BGRA) from stdin and finds the nearest one to each kept picture.
usage: near_frames.py <folder>      writes <folder>/near.txt: frame, shift, pixels that differ, box"""
import os, sys
import numpy as np
d = sys.argv[1]; W = 6; N = 256 * 208 * 4
k = {int(f[:5]): np.fromfile(f'{d}/{f}', np.uint8).reshape(208, 256, 3) for f in sorted(os.listdir(d)) if f.endswith('.rgb')}
best = {}; i = 0
while len(b := sys.stdin.buffer.read(N)) == N:
    i += 1; a = None
    for f in range(i - W, i + W + 1):
        if f in k:
            if a is None: a = np.frombuffer(b, np.uint8).reshape(208, 256, 4)[:, :, 2::-1]
            x = (a != k[f]).any(2); n = int(x.sum())
            if f not in best or n < best[f][1]:
                ys, xs = np.nonzero(x); best[f] = (i - f, n, (xs.min(), ys.min(), xs.max(), ys.max()) if n else ())
with open(f'{d}/near.txt', 'w') as o:
    for f, (s, n, box) in sorted(best.items()): print(f, s, n, *box, file=o)
