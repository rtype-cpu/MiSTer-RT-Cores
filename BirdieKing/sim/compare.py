#!/usr/bin/env python3
"""Checks every picture of a run pixel by pixel against a second renderer.

    compare.py <rom.bin> <run.state.gz> <run.pix.gz | run.rgb.gz> [bad.png]

The picture is drawn again here from the recorded tile RAM and registers. A MAME capture (.pix.gz) is
drawn by MAME's rules, a tb run (.rgb.gz) by the board's: other place of the crow, and the colour PROM
gets tile, balls and crow together. Pictures whose registers changed while they were drawn are counted
separately, as one state can't describe them.
"""
import gzip, sys
import numpy as np

rom = np.frombuffer(open(sys.argv[1], 'rb').read(), np.uint8)
mame = '.pix' in sys.argv[3]
bits = lambda a: ((a[..., None] >> np.arange(8)) & 1).astype(np.uint8)       # pixel 0 = bit 0
planes = [bits(rom[0xC000 + 0x2000 * i:0xE000 + 0x2000 * i].reshape(1024, 8)) for i in range(3)]
TILES = planes[0] * 4 + planes[1] * 2 + planes[2]
CROW = np.zeros((16, 32, 16), np.uint8)
for col in range(4):
    b = bits(rom[0x12000:0x12800].reshape(16, 4, 32)[:, col])
    for p in range(4): CROW[:, :, col * 4 + 3 - p] = b[:, :, p + 4] * 2 + b[:, :, p]
BALL = [bits(rom[a:a + 128].reshape(8, 16)) for a in (0x12800, 0x13000)]
c = rom[0x14000:0x14200].astype(int)
lev = lambda a, b, d: 139 * a + 79 * b + 37 * d
PAL = np.stack([lev(c & 1, c >> 1 & 1, c >> 2 & 1), lev(c >> 3 & 1, c >> 4 & 1, c >> 5 & 1), lev(c >> 6 & 1, c >> 7 & 1, 0)], -1).astype(np.uint8)

def put(dst, pic, x, y):
    h, w = pic.shape
    x0, y0 = max(x, 0), max(y, 0); x1, y1 = min(x + w, 256), min(y + h, 256)
    if x0 < x1 and y0 < y1: dst[y0:y1, x0:x1] |= pic[y0 - y:y1 - y, x0 - x:x1 - x]

def draw(s):
    vram = s[:2048].reshape(32, 32, 2); r = [int(v) for v in s[2048:2064]]
    flip = r[8] >> 2 & 1 if mame else int(s[2065])
    lo, hi = vram[..., 0].astype(int), vram[..., 1].astype(int)
    t = TILES[lo + (hi & 3) * 256]
    fx, fy = (hi & 4) != 0, (hi & 8) != 0
    t = np.where(fx[..., None, None], t[..., ::-1], t)
    t = np.where(fy[..., None, None], t[..., ::-1, :], t)
    tile = t.transpose(0, 2, 1, 3).reshape(256, 256)
    if flip: tile = tile[::-1, ::-1]
    b1, b2, cr = (np.zeros((256, 256), np.uint8) for _ in range(3))
    put(b1, BALL[0][r[9] & 7], -r[0] & 255 if mame else 256 - r[0], -r[1] & 255)
    put(b2, BALL[1][r[9] >> 3 & 7], -r[2] & 255 if mame else 256 - r[2], -r[3] & 255)
    pic, inv, x, y = CROW[r[8] >> 4], r[10] & 1, r[4], r[5]
    up = pic[::-1, ::-1]
    if inv: put(cr, up, *((256 - (-x & 255), 256 - (-y & 255)) if mame else (x + 5, y - 15)))
    else: put(cr, pic, *(((-x & 255) - 16, (-y & 255) - 16) if mame else (244 - x, 240 - y)))
    bank = (r[10] >> 1 & 3) << 7
    if mame:
        a = np.where(cr > 0, cr.astype(int) << 5, np.where(b2 > 0, 16, np.where(b1 > 0, 8, tile)))
    else: a = tile + (b1.astype(int) << 3) + (b2.astype(int) << 4) + (cr.astype(int) << 5)
    return PAL[a + bank][16:240], (cr > 0)[16:240].any(), (b1 | b2)[16:240].any()

bpp, sb = (4, 2064) if mame else (3, 2066)
n = bad = changed = crows = balls = flips = pix = 0; firsts = []; last = None; cache = None
with gzip.open(sys.argv[2]) as fs, gzip.open(sys.argv[3]) as fp:
    if mame: fp.read(256 * 224 * bpp)              # the script gets each picture one frame late
    while True:
        s, p = fs.read(sb), fp.read(256 * 224 * bpp)
        if len(s) < sb or len(p) < 256 * 224 * bpp: break
        a = np.frombuffer(s, np.uint8)
        got = np.frombuffer(p, np.uint8).reshape(224, 256, bpp)[..., 2::-1] if mame else np.frombuffer(p, np.uint8).reshape(224, 256, 3)
        n += 1
        if not mame and a[2064]: changed += 1; continue
        if s != last: cache = draw(a); last = s
        want, k, b = cache
        crows += k; balls += b; flips += int(a[2048 + 8] >> 2 & 1)
        d = (want != got).any(-1)
        if d.any():
            bad += 1; pix += int(d.sum())
            ys, xs = np.nonzero(d)
            if len(firsts) < 6: firsts.append((n - 1, int(d.sum()), 'x %d-%d y %d-%d' % (xs.min(), xs.max(), ys.min() + 16, ys.max() + 16), a[2048:].tobytes().hex(' ')))
            if len(sys.argv) > 4 and bad == 1:
                from PIL import Image
                Image.fromarray(np.concatenate([got, want, np.repeat(d[..., None] * np.uint8(255), 3, -1)], 1)).save(sys.argv[4])
print('%s: %d pictures, %d changed while drawn, %d compared (%d with crow, %d with balls, %d flipped), %d differ (%d pixels)'
      % (sys.argv[3], n, changed, n - changed, crows, balls, flips, bad, pix))
for f in firsts: print('  ', *f)
sys.exit(bad > 0)
