"""The picture worked out from the board's memory, to check pictures with."""
import numpy as np
class Model:
    def __init__(self, image):
        d = open(image, 'rb').read(); bits = lambda a, n: np.unpackbits(np.frombuffer(d[a:a + n], np.uint8))
        self.fg = bits(0xC000, 0x2000).reshape(1024, 8, 8)
        self.bg = (2 * bits(0xE000, 0x2000) + bits(0x10000, 0x2000)).reshape(1024, 8, 8)
        self.ob = (2 * bits(0x12000, 0x2000) + bits(0x14000, 0x2000)).reshape(256, 2, 2, 8, 8).transpose(0, 1, 3, 2, 4).reshape(256, 16, 16)
        p = [d[0x16000 + i] & 15 | (d[0x16100 + i] & 15) << 4 for i in range(224, 256)]
        r = lambda c: c << 5 | c << 2 | c >> 1
        self.pal = np.array([[r(c & 7), r(c >> 3 & 7), (c >> 6) * 85] for c in p] + [[0] * 3, [255] * 3], np.uint8)
    def draw(self, m):
        """m: a memory file of cap.lua. Gives numbers in pal, 32 black, 33 white."""
        t = lambda a: m[a:a + 0x400].reshape(32, 32).astype(int); big = lambda g: g.transpose(0, 2, 1, 3).reshape(256, 256).astype(int)
        at, fg = t(0x800), t(0x2000); scroll, lat = int(m[0x2800]), int(m[0x2801])
        c = np.roll(big(self.bg[t(0x1000) | (at & 8) << 5] + 4 * (at & 7)[..., None, None]), -scroll, 1)
        f = big(self.fg[fg & 127]); top = big((fg >> 7)[..., None, None] * np.ones((8, 8), int)) > 0
        c[(f > 0)] = 33
        for i in range(0, 0x400, 16):
            y, k, o, x = (int(m[0x1800 + i + j]) for j in (0, 1, 4, 5))
            p = self.ob[k & 63 | (lat >> 3 & 1) << 6 | (lat >> 5 & 1) << 7]; p = p[::-1] if k & 128 else p
            for r in range(16):
                l = 240 - y + r
                if 0 <= l < 256: q = p[r][:256 - x]; w = q > 0; c[l, x:x + 16][w] = (o & 7) * 4 + q[w]
        c[top] = 32 + f[top]
        return c[16:240]
