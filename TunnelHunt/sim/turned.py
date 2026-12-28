"""turned.py plain.vid turned.vid [log every]: is each turned picture the plain one with the rows reversed?"""
import sys, numpy as np
# With the log of the plain run, pictures are counted apart in which the program changed the motion
# object or the texts while the picture was drawn: both show old and new rows, but not the same ones.
busy = set()
if len(sys.argv) > 3:
    last = {}; e = int(sys.argv[4])
    for l in open(sys.argv[3]):
        if len(l.split()) != 5: continue
        f, r, _, a, v = l.split(); a = int(a, 16)
        if a >> 10 == 11 or a >> 9 == 15 or a>>12 == 1 or a == 0x2800:
            if last.get(a) != v and 1 <= int(r) < 240: busy.add(int(f))
            last[a] = v
    busy = {f // e for f in busy if f % e == 0}
P = 239 * 512; a, b = (np.memmap(f, np.uint8, 'r') for f in sys.argv[1:3]); n = min(a.size, b.size) // P; bad = tot = b2 = 0
for i in range(n):
    x = a[i * P:(i + 1) * P].reshape(239, 512); y = b[i * P:(i + 1) * P].reshape(239, 512)[::-1]; d = x != y
    if d.any() and i in busy: b2 += 1
    elif d.any():
        bad += 1; tot += d.sum(); r, c = np.nonzero(d)
        if bad <= 25: print(i, d.sum(), 'rows', r.min(), r.max(), 'columns', c.min(), c.max())
print('pictures', n, 'changed while drawn', len([i for i in busy if i < n]), 'of these different', b2, 'others different', bad, 'half pixels', tot)
