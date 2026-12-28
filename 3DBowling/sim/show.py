#!/usr/bin/env python3
"""show.py prefix out.png picture picture ... : pictures of a run, turned as a player sees them (clockwise)"""
import sys
from PIL import Image
p, o = sys.argv[1:3]; idx = [int(x) for x in open(p + '.idx')]; f = open(p + '.raw', 'rb'); W = 256; H = 224; ims = []
for n in sys.argv[3:]:
    f.seek(idx[int(n)] * W * H); d = f.read(W * H); mx = max(max(d), 1)
    ims.append(Image.frombytes('L', (W, H), bytes(v * 255 // mx for v in d)).rotate(-90, expand=True))
c = min(8, len(ims)); s = Image.new('L', (c * 232, (len(ims) + c - 1) // c * 264), 90)
for i, m in enumerate(ims): s.paste(m, (i % c * 232 + 4, i // c * 264 + 4))
s.save(o)
