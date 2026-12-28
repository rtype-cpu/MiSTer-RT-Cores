#!/usr/bin/env python3
"""sheet.py prefix every out.png [columns first last]: small upright pictures of a run."""
import sys
import numpy as np
from PIL import Image
p, ev, out = sys.argv[1], int(sys.argv[2]), sys.argv[3]
co = int(sys.argv[4]) if len(sys.argv) > 4 else 10
i = np.loadtxt(p + '.idx', int, ndmin=2)[:, 0]
r = np.memmap(p + '.raw', '<u4', 'r').reshape(-1, int(open(p.rsplit('/', 1)[0] + '/t.dim').read()), 512)
a, b = (int(sys.argv[5]), int(sys.argv[6])) if len(sys.argv) > 6 else (ev - 1, len(i))
f = lambda q: np.rot90(np.stack([q >> 16 & 255, q >> 8 & 255, q & 255], -1).astype(np.uint8), 1)
s = [np.array(Image.fromarray(f(r[i[k]])).resize((224, 298) if co <= 8 else (112, 149), Image.LANCZOS)) for k in range(a, min(b, len(i)), ev)]
s += [s[0] * 0] * (-len(s) % co)
Image.fromarray(np.vstack([np.hstack(s[k:k + co]) for k in range(0, len(s), co)])).save(out)
