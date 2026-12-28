#!/usr/bin/env python3
"""show.py <reference .pix.gz> <core .pix.gz> <picture number> <out.png>: both side by side, differences last"""
import gzip, sys
from PIL import Image, ImageChops
S = 280 * 216 * 4; im = []
for f in sys.argv[1:3]:
    g = gzip.open(f); g.read(S * (int(sys.argv[3]) - 1)); im.append(Image.frombytes('RGB', (280, 216), g.read(S), 'raw', 'BGRX'))
im.append(ImageChops.difference(*im)); o = Image.new('RGB', (860, 216), 'red')
for i, x in enumerate(im): o.paste(x, (i * 290, 0))
o.resize((1720, 432), 0).save(sys.argv[4])
