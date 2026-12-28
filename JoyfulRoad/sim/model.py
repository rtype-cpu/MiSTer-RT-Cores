"""Draws one picture from a memory dump of cap.lua, in plain Python, in MAME's direction.
board=False: MAME's rules. board=True: the schematics' rules: pages, the sprites' own colour
bank, background and sprites one line higher against the characters, both halves of the scenery.
With INV on the result is the picture in the order the board scans it, else it is the other way
round (turned by 180 degrees), as in MAME."""
import numpy as np
class Model:
    def __init__(s, rom):
        a = np.frombuffer(rom, np.uint8)[0x6000:]; bits = np.unpackbits; low = lambda x: bits(x, bitorder='little')
        c1, c2 = (low(a[i:i + 0x1000]).reshape(256, 8, 2, 8) for i in (0, 0x1000))
        s.text = c1[:, :, 0] * 8 + c1[:, :, 1] * 4 + c2[:, :, 0] * 2 + c2[:, :, 1]
        s.layout = a[0x2000:0x3000].reshape(4, 256, 4)
        b = bits(a[0x3000:0x4000]).reshape(256, 8, 4, 4)       # odd byte first
        s.back = (b[:, :, 2] * 8 + b[:, :, 3] * 4 + b[:, :, 0] * 2 + b[:, :, 1]).repeat(2, 2)
        o = lambda i: low(a[i:i + 0x2000]).reshape(2, 128, 32, 8).transpose(1, 2, 0, 3).reshape(128, 32, 16)
        s.obj = [o(0x8000) * 4 + o(0x6000) * 2 + o(0x4000), o(0xa000) * 7]
        p = a[0xc000:0xc100].astype(int); w = lambda v: (v & 1) * 0x21 + (v >> 1 & 1) * 0x47 + (v >> 2 & 1) * 0x97
        s.pal = np.stack([w(p), w(p >> 3), (p >> 6 & 1) * 0x52 + (p >> 7) * 0xad], 1).astype(np.uint8)
    def draw(s, st, board=True):
        a = np.frombuffer(st, np.uint8).astype(int)
        first, down, scroll, mode, latch = (int(x) for x in a[0x1d00:0x1d05]); bank = cl = latch & 3; pg = bp = tp = 0
        if board: cl, pg, bp, tp = latch >> 2 & 3, mode & 1, mode >> 1 & 3, mode >> 3 & 1
        ox, ot, oa = (a[i + pg * 0x400:i + pg * 0x400 + 0x400] for i in (0, 0x800, 0x1000))
        back, text = a[0x1800 + bp * 256:][:256], a[0x1c00 + tp * 128:][:128]
        inv = board and latch >> 4 & 1
        # the line of the scenery (512) at the picture's first line
        base = 0 if not board else (down - 1 + 256 * (first >> 7) if inv else 17 - down + 256 * (1 - (first >> 7))) & 511
        big = np.zeros((512, 512), int)
        for x in range(64):
            for y in range(64): big[y * 8:y * 8 + 8, x * 8:x * 8 + 8] = s.back[s.layout[y & 3, back[(x >> 2) << 4 | y >> 2 & 15], x & 3]]
        big = big if board else np.vstack([big[:256], big[:256]])
        pic = np.roll(np.roll(big, -(scroll * 2 + (mode >> 7) + 208), 1), -base, 0)[:240, :320] + 64 + bank * 16
        for i in range(first & 63, (first & 63) + 64):
            for n in range(-1, 9) if board else range(8):
                j = (base // 32 + n) & 15; k = j << 6 | i & 63; at = oa[k]
                if not at & 128: continue
                x = 2 * ((-32 - scroll - (ox[k] >> 1 | ot[k] & 128)) & 255) - 144 - (mode >> 7)
                y = (base // 32 + n) * 32 + (at >> 2 & 31) - base
                g = s.obj[mode >> 6 & 1][127 - (ot[k] & 127)].repeat(2, 1); t = max(0, -y); h = min(32, 240 - y); l, r = max(0, -x), min(32, 320 - x)
                if h <= t or r <= l: continue
                g = g[t:h, l:r]; v = pic[y + t:y + h, x + l:x + r]; v[g != 7] = 128 + (cl * 4 + 3 - (at & 3)) * 8 + g[g != 7]
        rows = (s.text[text] + bank * 16).reshape(4, 32, 8, 8).reshape(4, 256, 8)[:, 16 if inv else 0:][:, :240]
        for x, r in ((0, 1), (8, 0), (304, 3), (312, 2)): pic[:, x:x + 8] = rows[r]
        return s.pal[pic]
