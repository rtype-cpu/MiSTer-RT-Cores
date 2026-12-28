#!/usr/bin/env python3
"""picgz.py run_dir prefix out.png every frame... : pictures from the packed file, upright, side by side"""
import sys, gzip, numpy as np
from PIL import Image
d, p, o, ev = sys.argv[1:5]; F = [int(x) for x in sys.argv[5:]]; S = 256*224*4
idx = [int(x) for x in open(f'{d}/{p}.idx')]; want = {f: idx[f] for f in F}; g = gzip.open(f'{d}/{p}.raw.gz'); pic = {}; n = 0
while n <= max(want.values()):
    b = g.read(S)
    if len(b) < S: break
    if n in want.values(): pic[n] = b
    n += 1
W, c = 230, 6; im = Image.new('RGB', (W*c-6, 262*((len(F)+c-1)//c)-6), (90, 90, 90))
for k, f in enumerate(F):
    a = np.frombuffer(pic[want[f]], np.uint8).reshape(224, 256, 4)[:, :, 2::-1]; im.paste(Image.fromarray(np.rot90(a, -1).copy()), (k % c*W, k//c*262))
im = im.resize((im.width*2, im.height*2), 0); im.save(o)
