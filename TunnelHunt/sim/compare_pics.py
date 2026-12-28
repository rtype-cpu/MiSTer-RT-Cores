"""compare_pics.py core.vid mame.raw [shift of the frames] [out.png]: compares pictures with MAME.
The colours differ (MAME makes them up), so the colour RAM byte of the core is matched with the MAME
colour it mostly stands for. Prints how many pixels differ and where."""
import sys, collections, numpy as np
a = np.fromfile(sys.argv[1], np.uint8); a = a[:a.size // (239 * 512) * 239 * 512].reshape(-1, 239, 512)
b = np.memmap(sys.argv[2], np.uint32, 'r'); b = b[:b.size // (240 * 256) * 240 * 256].reshape(-1, 240, 256) & 0xffffff
def pair(i, s, dy, dx, half=0):          # same part of both pictures
    x = a[i][:, half::2]; y = b[i + s]
    x = x[max(0, -dy):239 - max(0, dy - 1)]; y = y[max(0, dy):][:len(x)]; x = x[:len(y)]
    return (x[:, dx:], y[:, :256 - dx]) if dx >= 0 else (x[:, :dx], y[:, -dx:])
def match(p):
    x, y = p; j = x.astype(np.int64) << 24 | y; v, c = np.unique(j, return_counts=True); best = {}
    for q, n in zip(v, c):
        if n > best.get(q >> 24, (0, 0))[0]: best[q >> 24] = (n, q & 0xffffff)
    t = np.zeros(256, np.int64)
    for k, (n, q) in best.items(): t[k] = q
    return t[x] != y
if len(sys.argv) > 3: shifts = [int(sys.argv[3])]
else: shifts = [-1, 0, 1]
t = [i for i in range(60, min(len(a), len(b)) - 2, 12)][:12]; res = []
for s in shifts:
    for dy in range(-3, 4):
        for dx in range(-4, 5):
            for h in (0, 1): res.append((sum(int(match(pair(i, s, dy, dx, h)).sum()) for i in t), s, dy, dx, h))
res.sort(); print('best (pixels, frame shift, row shift, column shift, half pixel):', res[:4]); _, s, dy, dx, h = res[0]
z = collections.Counter(); per = []
heat = np.zeros((239, 256), np.int64)
for i in range(2, min(len(a), len(b) - s) - 1):
    d = match(pair(i, s, dy, dx, h)); per.append((int(d.sum()), i)); heat[:d.shape[0], :d.shape[1]] += d
n = len(per); print('pictures', n, 'exact', sum(p == 0 for p, _ in per), 'median pixels different', np.median([p for p, _ in per]), 'worst', sorted(per)[-6:])
print('by column / 32:', heat.sum(0).reshape(-1, 32)[:].sum(1) if heat.shape[1] % 32 == 0 else ''); print('by row / 20:', [int(heat[r:r + 20].sum()) for r in range(0, 239, 20)])
if len(sys.argv) > 4:
    from PIL import Image
    pick = [i for i in range(20, n, max(1, n // 12))][:12]; im = []
    for i in pick:
        d = match(pair(i, s, dy, dx, h)); x, y = pair(i, s, dy, dx, h)
        rgb = np.stack([y >> 16 & 255, y >> 8 & 255, y & 255], -1).astype(np.uint8) // 2; rgb[d] = (255, 255, 255)
        im.append(np.pad(np.transpose(rgb, (1, 0, 2)), ((0, 262 - rgb.shape[1]), (0, 246 - rgb.shape[0]), (0, 0)), constant_values=90))
    im += [np.zeros_like(im[0])] * (-len(im) % 6); Image.fromarray(np.vstack([np.hstack(im[k:k + 6]) for k in range(0, len(im), 6)])).save(sys.argv[4])
