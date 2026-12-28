#!/usr/bin/env python3
"""render.py <rom.bin> <prefix of ram+log> <prefix of pictures> [second]: draws the pictures in Python from the
memory and compares all 15 colour bits with those of the core (the comparison with MAME has 12). A picture of
the running core counts when the memory was the same at both ends of the frame."""
import sys, numpy as np
Y, X = np.mgrid[16:240, 0:256]
class Render:
    def __init__(s, rom, second):
        rom = np.fromfile(rom, np.uint8); px = lambda b: np.stack([b >> 4, b & 15], -1).reshape(-1); s.second = second
        s.bg = px(rom[0x10000:0x20000]).reshape(2048, 8, 8); t = px(rom[0x20000:0x40000]).reshape(1024, 2, 16, 8); s.fg = np.concatenate([t[:, 0], t[:, 1]], 2)
    def flip(s, r): return r.get(0xc014, 0) >> 7 if s.second else r.get(0xc014, 0) & 1
    def __call__(s, m, r, pal=None):     # memory from c400, registers, another palette
        g = lambda a: r.get(a, 0); pal = m if pal is None else pal
        if s.second: sx, sy = g(0xc010) | g(0xc011) << 8, g(0xc012) | g(0xc013) << 8
        else: sx, sy = g(0xc021) | g(0xc020) << 8, g(0xc023) | g(0xc022) << 8
        x, y = (X ^ 255, Y ^ 255) if s.flip(r) else (X, Y)
        k = (y >> 3) + (x >> 3) * 32; b0, b1 = m[0x400 + 2 * k].astype(int), m[0x401 + 2 * k].astype(int)
        c = (b1 >> 4) * 16 + s.bg[b0 | (b1 & 7) << 8, y & 7, x & 7]
        u, v = (x + sx) & 1023, (y + sy) & 511; k = (v >> 4 & 15) + (u >> 4) * 16 + (v >> 8) * 1024; b0, b1 = m[0xc00 + 2 * k].astype(int), m[0xc01 + 2 * k].astype(int)
        p = s.fg[b0 | (b1 & 3) << 8, v & 15, u & 15]; c = np.where(p != 15, 256 + (b1 >> 4) * 16 + p, c)
        h, l = pal[2 * c].astype(int), pal[2 * c + 1].astype(int); e = lambda n, low: (lambda q: q << 3 | q >> 2)(n << 1 | low & 1)
        return e(h >> 4, l >> 3) << 16 | e(h & 15, l >> 2) << 8 | e(l >> 4, l >> 1)
def registers(log):      # at the start of every frame
    regs, R = {}, []
    for l in open(log):
        q = l.split()
        if q[1] == 'reg': regs[int(q[2], 16)] = int(q[3], 16)
        elif q[1] == 'frame': R.append(dict(regs))
    return R
if __name__ == '__main__':
    A, P = sys.argv[2:4]; draw = Render(sys.argv[1], 'second' in sys.argv); R = registers(A + '.log')
    ram = np.memmap(A + '.ram', np.uint8, 'r').reshape(-1, 0x3c00); raw = np.memmap(P + '.raw', '<u4', 'r').reshape(-1, 224, 256); ix = np.loadtxt(P + '.idx', int)
    best = None
    for off in (0, 1, -1):
        n = ok = fl = 0; bad = []
        for i in range(5, min(len(ram), len(ix), len(R)) - 3):
            if ix[i + off] < 0 or not (np.array_equal(ram[i][:0x1c00], ram[i - 1][:0x1c00]) and np.array_equal(ram[i][:0x1c00], ram[i + 1][:0x1c00]) and R[i] == R[i - 1] == R[i + 1]): continue
            d = draw(ram[i], R[i]); n += 1; fl += draw.flip(R[i]); c = int((raw[ix[i + off]] != d).sum()); ok += not c
            if c: bad.append((i, c))
        if best is None or ok > best[1]: best = (n, ok, fl, off, bad[:5])
    print('drawn from the memory, all 15 colour bits: %d still pictures, %d equal, %d of them flipped (offset %d) %s' % best)
