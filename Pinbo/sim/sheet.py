#!/usr/bin/env python3
"""sheet.py prefix out.png frame ... : pictures of a run, turned upright"""
import sys, zlib, struct
import numpy as np
p, out = sys.argv[1:3]; fr = [int(x) for x in sys.argv[3:]]
r = np.memmap(p + '.raw', '<u4', 'r').reshape(-1, 224, 256); i = np.loadtxt(p + '.idx', int)
t = [np.pad(np.rot90(r[i[f]], -1), 2) for f in fr if f < len(i)]
while len(t) % 5: t.append(t[0] * 0)
a = np.vstack([np.hstack(t[k:k + 5]) for k in range(0, len(t), 5)])
rgb = np.stack([a >> 16 & 255, a >> 8 & 255, a & 255], 2).astype('u1'); h, w, _ = rgb.shape
c = lambda n, d: struct.pack('>I', len(d)) + n + d + struct.pack('>I', zlib.crc32(n + d))
open(out, 'wb').write(b'\x89PNG\r\n\x1a\n' + c(b'IHDR', struct.pack('>IIBBBBB', w, h, 8, 2, 0, 0, 0)) + c(b'IDAT', zlib.compress(b''.join(b'\0' + rgb[y].tobytes() for y in range(h)))) + c(b'IEND', b''))
