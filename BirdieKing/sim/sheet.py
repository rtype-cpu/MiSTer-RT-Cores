#!/usr/bin/env python3
"""Contact sheet of a MAME capture or a tb run.  sheet.py <pix.gz | rgb.gz> <out.png> <first> <step> [count]"""
import gzip, sys
import numpy as np
from PIL import Image
f, out, first, step = sys.argv[1], sys.argv[2], int(sys.argv[3]), int(sys.argv[4])
count = int(sys.argv[5]) if len(sys.argv) > 5 else 20
bpp = 4 if '.pix' in f else 3
size = 256 * 224 * bpp
pics = []
with gzip.open(f) as g:
    n = 0
    while len(pics) < count:
        d = g.read(size)
        if len(d) < size: break
        if n >= first and (n - first) % step == 0:
            a = np.frombuffer(d, np.uint8).reshape(224, 256, bpp)
            pics.append(np.rot90(a[:, :, 2::-1] if bpp == 4 else a, 1 if '-cw' not in sys.argv else -1))
        n += 1
w = 10
s = Image.new('RGB', (w * 228, ((len(pics) + w - 1) // w) * 260))
for i, p in enumerate(pics): s.paste(Image.fromarray(np.ascontiguousarray(p)), (i % w * 228, i // w * 260))
s.save(out); print(len(pics), 'pictures')
