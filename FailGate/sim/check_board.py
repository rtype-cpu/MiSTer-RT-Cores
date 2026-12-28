#!/usr/bin/env python3
"""check_board.py <tb prefix> [mame prefix, not used] : the core with its own rules against pictures drawn here
from the memory as it is when the picture starts (line 15): scroll positions, sprite buffer, text, colours."""
import sys, os
import numpy as np
A = sys.argv[1]; W, H, S = 256, 224, 8 + 1 + 512 + 2048 + 512
rom = np.fromfile(os.environ.get('ROM', 'roms/rom.bin'), np.uint8).astype(int)
flip = any(a in ('flip', 'flip=1') for a in sys.argv[2:])
raw = np.memmap(A + '.raw', '<u4', 'r').reshape(-1, H, W); idx = np.loadtxt(A + '.idx', int, ndmin=1)
st = np.fromfile(A + '.st', np.uint8).reshape(-1, S)
def words(a, b): q = rom[a:b]; return q[::2] | q[1::2] << 8
bmap, fmap = words(0, 0x40000), words(0xC0000, 0xD0000)
def sheet(a, b, order, n):
    w = (rom[a:b:2] | rom[a + 1:b:2] << 8)[:, None]; k = 3 - np.arange(4)
    p = sum(((w >> (k + o)) & 1) << (3 - i) for i, o in enumerate(order)).reshape(n, 2, 16, 8)      # half, line, 8 pixels
    return np.concatenate([p[:, 0], p[:, 1]], 2)
O = (4, 0, 12, 8)
btile, ftile = sheet(0x40000, 0x80000, O, 2048), sheet(0x80000, 0xC0000, O, 2048)
otile = sheet(0xD0000, 0xF0000, O, 1024)
t = rom[0x112000:0x114000]
two = lambda b: np.stack([(b >> (4 + i) & 1) << 1 | (b >> i & 1) for i in 3 - np.arange(4)], 1)
char = np.concatenate([two(t[1::2]), two(t[::2])], 1).reshape(512, 8, 8)
clut = [rom[0x114000 + 256 * i:0x114100 + 256 * i] for i in range(4)]     # text, back, fore, sprites
Y, X = np.mgrid[16:240, 0:256]
def draw(s):
    bx, by, fx, fy = s[:8].view('<u2').astype(int); c = int(s[8]); b = s[9:521].astype(int).reshape(128, 4)
    tx = s[521:2569].astype(int).reshape(32, 32, 2); pal = s[2569:2825].astype(int); ext = s[2825:3081].astype(int)
    out = np.full((H, W), 0x80)
    def layer(base, col, pen, cl):
        p = cl[col << 4 | pen]; m = p & 64 == 0; out[m] = base + (p[m] & 63)
    if not c & 4:
        u, v = X + (bx & 0x7fff), Y + (by & 0x3ff); e = bmap[(v >> 8 & 3) * 32768 + (u >> 8 & 127) * 256 + (v >> 4 & 15) * 16 + (u >> 4 & 15)]
        layer(0x80, e & 15, btile[(e >> 4 & 7) << 8 | e >> 8, v & 15, u & 15], clut[1])
    if not c & 2:
        u, v = X + (fx & 0xfff), Y + (fy & 0x7ff); e = fmap[(v >> 8 & 7) * 4096 + (u >> 8 & 15) * 256 + (v >> 4 & 15) * 16 + (u >> 4 & 15)]
        layer(0, e & 15, ftile[(e >> 4 & 7) << 8 | e >> 8, v & 15, u & 15], clut[2])
    if c & 1:
        o = np.zeros((272, 528), int)
        for x, y, a, n in b[::-1][:, [3, 2, 1, 0]]:
            x -= (a & 128) << 1; g = otile[(a >> 4 & 3) << 8 | n]
            for j in range(16):
                r = (y + j) & 255; d = o[r, x + 256:x + 272]; m = g[j] != 0; d[m] = (a & 15) << 4 | g[j][m]
        p = clut[3][o[16:240, 256:512]]; m = p & 64 == 0; out[m] = 0x40 + (p[m] & 63)
    if c & 8:
        e = tx[Y >> 3, X >> 3]
        p = clut[0][(e[..., 1] & 15) << 2 | char[e[..., 0] << 1 | e[..., 1] >> 5 & 1, Y & 7, X & 7]]; m = p & 64 == 0; out[m] = 0xC0 + (p[m] & 63)
    g, r, l = pal[out] >> 4, pal[out] & 15, ext[out] & 15
    p = (r * 17) << 16 | (g * 17) << 8 | l * 17
    return p[::-1, ::-1] if flip else p
n = len(idx); step = max(1, n // int(os.environ.get('CHECK', 600))); bad = []
fr = [i for i in range(2, n, step)]
late = 0
for i in fr:
    p = raw[idx[i]] & 0xffffff; d = p != draw(st[i])
    if d.any() and i + 1 < n:      # the program can write while the picture is shown: then each pixel is the old or the new one
        q = st[i + 1].copy(); q[9:521] = st[i][9:521]; u, w = q.copy(), q.copy(); u[:9] = st[i][:9]; w[521:] = st[i][521:]
        e = d & (p != draw(q)) & (p != draw(u)) & (p != draw(w))     # scroll positions and memory, each old or new
        if not e.any(): late += 1; continue
        d = e
    if d.any(): r = np.flatnonzero(d.any(1)); bad.append((i, int(d.sum()), int(r[0]), int(r[-1])))
print(f'own rules: {len(fr)} of {n} frames checked, equal {len(fr) - len(bad) - late}, equal with a write during the picture {late}, different {len(bad)} (frame, pixels, first line, last line) {bad[:10]}')
text = st[-1][521:2569].reshape(32, 32, 2)[..., 0]     # the picture lies on its side: columns are lines of text
print('text at the end:', ' | '.join(l for l in (''.join(chr(c) if 32 < c < 127 else ' ' for c in text[::-1, x]).strip() for x in range(32)) if l))
