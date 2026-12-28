#!/usr/bin/env python3
"""Checks that a picture MAME never shows is two of its pictures joined: the core draws with
the beam, so a change of the video memory halfway shows from that line on, while MAME draws
the whole picture at the end. Reads MAME's pictures (BGRA) from stdin.
usage: split_frames.py <folder>     prints frame, pixels that differ from the nearest picture, lines that no MAME picture within 4 frames has,
the pixels in them that differ from the nearest one, and the pixels no MAME picture has"""
import os, sys
import numpy as np
d = sys.argv[1]; W = 4; N = 256 * 208 * 4
k = {int(f[:5]): np.fromfile(f'{d}/{f}', np.uint8).reshape(208, 256, 3) for f in sorted(os.listdir(d)) if f.endswith('.rgb')}
full = {f: 1 << 20 for f in k}; line = {f: np.full(208, 999) for f in k}; pix = {f: np.ones((208, 256), bool) for f in k}; i = 0
while len(b := sys.stdin.buffer.read(N)) == N:
    i += 1; a = None
    for f in range(i - W, i + W + 1):
        if f in k:
            if a is None: a = np.frombuffer(b, np.uint8).reshape(208, 256, 4)[:, :, 2::-1]
            x = (a != k[f]).any(2); n = x.sum(1); full[f] = min(full[f], int(n.sum())); line[f] = np.minimum(line[f], n); pix[f] &= x
for f in sorted(k): print(f, full[f], int((line[f] > 0).sum()), int(line[f].sum()), int(pix[f].sum()))
