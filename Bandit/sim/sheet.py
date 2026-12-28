#!/usr/bin/env python3
"""sheet.py prefix every out.png [cols] [first] : small pictures of a MAME run"""
import sys, gzip
import numpy as np
from PIL import Image
p, ev, o = sys.argv[1], int(sys.argv[2]), sys.argv[3]; cols = int(sys.argv[4]) if len(sys.argv) > 4 else 10; first = int(sys.argv[5]) if len(sys.argv) > 5 else 0
idx = np.loadtxt(p + '.idx', int); f = gzip.open(p + '.raw.gz'); n = -1; t = []
for i in range(first, len(idx), ev):
    while n < idx[i]: d = f.read(256 * 240 * 4); n += 1
    x = np.frombuffer(d, '<u4').reshape(240, 256); t.append(np.rot90(np.stack([x >> 16 & 255, x >> 8 & 255, x & 255], -1).astype(np.uint8), -1))
    if len(t) >= cols * 5: break
while len(t) % cols: t.append(t[-1] * 0)
Image.fromarray(np.vstack([np.hstack(t[i:i + cols]) for i in range(0, len(t), cols)])).save(o)
