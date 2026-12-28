"""picture_list.py core.vid mame.raw every shift out.csv [out.png]: how many of the 61,184 pixels differ in each picture.
Same way as compare_pics.py: colours matched in each picture, core row = MAME row - 1, whole pixels. Core picture n is
compared with MAME picture n + shift. "map": where: each differing pixel is an edge (the other picture has the
pixel's colour right next to it) or not. The .png shows the worst ones: core, MAME, differences."""
import sys, csv, numpy as np
A, B, every, s, out = sys.argv[1], sys.argv[2], int(sys.argv[3]), int(sys.argv[4]), sys.argv[5]
a = np.memmap(A, np.uint8, 'r'); a = a[:a.size // (239 * 512) * 239 * 512].reshape(-1, 239, 512)
b = np.memmap(B, np.uint32, 'r'); b = b[:b.size // (240 * 256) * 240 * 256].reshape(-1, 240, 256)
def one(i, dy=1, dx=0, h=0):
    x = np.asarray(a[i][:, h::2]); y = np.asarray(b[i + s]) & 0xffffff; y = y[dy:]; x = x[:len(y)]
    j = x.astype(np.int64) << 24 | y; v, c = np.unique(j, return_counts=True); best = {}
    for q, n in zip(v, c):
        if n > best.get(q >> 24, (0, 0))[0]: best[q >> 24] = (n, q & 0xffffff)
    t = np.zeros(256, np.int64)
    for k, (n, q) in best.items(): t[k] = q
    m = t[x]; return x, y, m, m != y
rows = []
for i in range(min(len(a), len(b) - s)):
    x, y, m, d = one(i); near = np.zeros_like(d)
    for dy in range(-2, 3):
        for dx in range(-2, 3): near |= (np.roll(m, (dy, dx), (0, 1)) == y) & (np.roll(y, (dy, dx), (0, 1)) == m)
    rows.append((i * every, int(d.sum()), int((d & ~near).sum()), len(np.unique(y))))
with open(out, 'w', newline='') as f: w = csv.writer(f); w.writerow(['picture', 'pixels_different', 'not_an_edge', 'mame_colours']); w.writerows(rows)
q = np.array(rows)[:, 1]; e = np.array(rows)[:, 2]
print('pictures', len(q), 'exact', int((q == 0).sum()), 'median', np.median(q), '95th percentile', round(float(np.percentile(q, 95)), 1), 'worst', q.max(), 'not edges: median', np.median(e), 'worst', e.max())
order = np.argsort(-q); print('worst pictures', [(rows[i][0], rows[i][1], rows[i][2]) for i in order[:8]])
if len(sys.argv) > 6:
    from PIL import Image
    im = []
    for i in order[:6]:
        x, y, m, d = one(i); rgb = lambda z: np.stack([z >> 16 & 255, z >> 8 & 255, z & 255], -1).astype(np.uint8)
        k = rgb(y) // 2; k[d] = 255; im.append(np.vstack([np.pad(np.transpose(z, (1, 0, 2)), ((0, 6), (0, 6), (0, 0)), constant_values=90) for z in (rgb(m), rgb(y), k)]))
    Image.fromarray(np.hstack(im)).save(sys.argv[6])
