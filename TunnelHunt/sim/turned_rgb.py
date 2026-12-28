"""turned_rgb.py plain.vid turned.vid rows|pixels: same check as turned.py after video_out (rgb=1)"""
import sys, numpy as np
P = 239 * 512 * 3; a, b = (np.memmap(f, np.uint8, 'r') for f in sys.argv[1:3]); n = min(a.size, b.size) // P; bad = 0
for i in range(n):
    x, y = (z[i * P:(i + 1) * P].reshape(239, 512, 3) for z in (a, b)); y = y[::-1] if sys.argv[3] == 'rows' else y[:, ::-1]; d = (x != y).any(2)
    if d.any():
        bad += 1; r, c = np.nonzero(d)
        if bad < 8: print(i, d.sum(), 'rows', r.min(), r.max(), 'columns', c.min(), c.max())
print('pictures', n, 'with something in them', sum(int(a[i * P:(i + 1) * P].max()) > 0 for i in range(n)), 'different', bad)
