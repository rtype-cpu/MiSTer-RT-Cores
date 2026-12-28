#!/usr/bin/env python3
"""Draws a picture from a memory dump and the ROM image, as the board does
(and as MAME does, when the sprites come from the same dump)."""
import numpy as np
def dots(b): return np.stack([(b >> s) & 1 for s in range(7, -1, -1)], -1)
class Model:
    def __init__(self, image):
        g = np.fromfile(image, np.uint8)[0x40000:]
        def nib(a, b):          # two bytes, four dots
            A, B = dots(a), dots(b)
            return A[..., :4] * 8 + A[..., 4:] * 4 + B[..., :4] * 2 + B[..., 4:]
        t = g[:0x40000].reshape(-1, 8, 4)
        self.tile = np.concatenate([nib(t[..., 2], t[..., 3])[..., ::-1], nib(t[..., 0], t[..., 1])[..., ::-1]], -1)
        s = g[0x40000:].reshape(-1, 2, 16, 4)
        half = np.concatenate([nib(s[..., 0], s[..., 1]), nib(s[..., 2], s[..., 3])], -1)
        self.obj = np.concatenate([half[:, 0], half[:, 1]], -1)
    def draw(self, ram, objects=None, turn=True):         # turn=False: upright as in MAME, which leaves out the flip
        m = np.frombuffer(ram, np.uint8).astype(int); o = m if objects is None else np.frombuffer(objects, np.uint8).astype(int)
        out, scroll = m[0x1700], m[0x1617] | (m[0x1606] & 1) << 8
        y, x = np.mgrid[0:256, 0:256]
        s = np.where((y < 64) & bool(out & 2), 0, scroll); bx = (x + s) & 511
        a = ((bx >> 3) * 32 + (y >> 3)) * 2
        code = m[a] | (m[a + 1] & 0xF0) << 4 | (out & 16) << 8
        pen = self.tile[code, y & 7, bx & 7].astype(int); pic = 0x100 + (m[a + 1] & 15) * 16 + pen
        for n in range(127, -1, -1):
            c, at, oy, ox = o[0x3E00 + n * 4:0x3E04 + n * 4]
            t = self.obj[c | (at & 0x70) << 4]; ox -= (at & 0x80 ^ (0x80 if turn and out & 0x80 and ox >= 0xF0 else 0)) * 2
            y0, y1, x0, x1 = oy, min(oy + 16, 256), max(ox, 0), min(ox + 16, 256)
            if x1 <= x0: continue
            p = t[:y1 - y0, x0 - ox:x1 - ox]; w = pic[y0:y1, x0:x1]; w[p != 15] = (at & 15) * 16 + p[p != 15]
        c = m[0x1000 + pic] | m[0x1200 + pic] << 8
        rgb = np.stack([c & 15, c >> 4 & 15, c >> 8 & 15], -1) * 17
        rgb[pic & 15 == 15] = 0
        rgb = rgb[16:240].astype(np.uint8)
        return rgb[::-1, ::-1] if turn and out & 0x80 else rgb
