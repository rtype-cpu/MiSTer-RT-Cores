"""Draws one picture from a memory dump of cap.lua, in plain Python.
rule 'mame':  as MAME 0.289 draws it (17 opaque dots at each end)
rule 'board': two opaque columns of 8 dots at each end, as the core does it"""
import numpy as np
class Model:
    def __init__(s, rom):
        a = np.frombuffer(rom, np.uint8); p = a[0x22000:0x22500]; bits = np.unpackbits
        def chars(lo, hi): return (bits(a[hi:hi + 0x1000]) * 2 + bits(a[lo:lo + 0x1000])).reshape(512, 8, 8)
        s.text, s.back, s.cell = chars(0x1e000, 0x1f000), chars(0x20000, 0x21000), p[0x400:] & 15
        g = (bits(a[0x16000:0x1a000]) * 2 + bits(a[0x1a000:0x1e000])).reshape(2, 512, 16, 8)
        s.obj = np.concatenate([g[1], g[0]], 2)
        w = lambda v: (v & 1) * 0x21 + (v >> 1 & 1) * 0x47 + (v >> 2 & 1) * 0x97
        v = p[:0x200].astype(int) & 15 | (p[0x200:0x400].astype(int) & 15) << 4
        s.pal = np.stack([w(v), w(v >> 3), w(v >> 5 & 6)], 1).astype(np.uint8)
    def draw(s, st, rule='mame'):
        a = np.frombuffer(st, np.uint8).astype(int); spr, text, back, attr = a[:0x400], a[0x400:0x800], a[0x800:0xc00], a[0xc00:0x1000]
        scroll, bank, flip = (int(x) for x in a[0x1000:0x1003])
        big = lambda t: t.reshape(32, 32, 8, 8).swapaxes(1, 2).reshape(256, 256)
        idx = np.arange(1024)
        tp = big(s.text[text + bank * 256]); tc = big(np.broadcast_to(s.cell[idx >> 2 & 0xe0 | idx & 31][:, None, None], (1024, 8, 8)))
        bp = big(s.back[back + (attr >> 3 & 1) * 256]); ba = big(np.broadcast_to(attr[:, None, None], (1024, 8, 8)))
        bp, ba = np.roll(bp, -scroll, 1), np.roll(ba, -scroll, 1)
        if flip: tp, tc, bp, ba = (x[::-1, ::-1] for x in (tp, tc, bp, ba))
        bc = 0x100 + (ba & 7 | ba >> 3 & 8).astype(int) * 4 + bp
        far = ba >> 7 == 1
        pic = np.where(far, bc, 0x100)
        for i in range(0, 0x400, 4):
            y0, c, f, x0 = (int(x) for x in spr[i:i + 4]); y, x = (248 - y0) & 255, (x0 - 8) & 255
            g = s.obj[c & 127 | (f & 0x30) << 3]; fx = f >> 7
            if flip: x = (240 - x) & 255; fx ^= 1
            if fx: g = g[:, ::-1]
            if c >> 7: g = g[::-1]
            h, w = min(16, 256 - y), min(16, 256 - x); g = g[:h, :w]; v = pic[y:y + h, x:x + w]; v[g > 0] = (f & 15) * 4 + g[g > 0]
        pic = np.where(~far & (bp > 0), bc, pic)
        e = 17 if rule == 'mame' else 16; solid = (np.arange(256) < e) | (np.arange(256) >= 256 - e)
        pic = np.where((tp > 0) | solid, tc.astype(int) * 4 + tp, pic)
        return s.pal[pic[16:240]]
