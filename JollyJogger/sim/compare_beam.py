#!/usr/bin/env python3
"""compare_beam.py <image> <capture folder> <simulation prefix> [prefix without flip]: explains every dot of the finished
pictures of a running game. Needs EVERY=1 captures and a simulation with mame=1 every=1 wlog=<prefix>.wr.

1. MAME's drawing rules, written out here in Python, are checked against MAME: picture k from the
   memory MAME has at frame k.
2. The core's memory at each interrupt is checked against MAME's.
3. The same rules draw every picture of the core dot by dot, each dot from the memory as it is when
   the beam gets there (interrupt memory plus the writes since then), the sprites of a line from the
   memory in the blanking before it. Dots next to a write (3 dots, or a sprite write in that
   blanking) may be from before or after it.
With the second prefix the simulation is one with flip=1 (our Flip Screen): every picture must be the
other one turned by 180 degrees, or fit when it is drawn from the memory in this order.
"""
import glob, os, sys, numpy as np
img, cap, sim = sys.argv[1:4]; plain = sys.argv[4] if len(sys.argv) > 4 else None; R = np.frombuffer(open(img, 'rb').read(), np.uint8); G = R[0x8000:]; sp = 'fspider' in img
P = G[0x3000:0x3020].astype(int)
w3 = lambda b: (b & 1) * 0x21 + (b >> 1 & 1) * 0x47 + (b >> 2 & 1) * 0x97
PAL = w3(P & 7) << 16 | w3(P >> 3 & 7) << 8 | (P >> 6 & 1) * 0x52 + (P >> 7 & 1) * 0xad
DOT = np.array([(d & 1) * 0xff0000 | (d >> 1 & 1) * 0xff00 | (d >> 2 & 1) * 0xff for d in range(8)])
X = np.arange(256)
def sprites(m, y):                       # pens of the line, 0 = nothing
    f = m[0x6500]; fx, fy = f & 1, f >> 1 & 1; at = m[0x440:0x480]; line = np.zeros(256, int)
    for i in range(16):
        oy, code, col, ox = (int(v) for v in at[4 * i:4 * i + 4])
        row = y - ((oy if fy else 240 - oy) + (i < 3))
        if row < 0: row += 512
        if row > 15: continue
        sy = row ^ (15 if (code >> 7) ^ fy else 0); left = 239 - ox if fx else ox + 1
        x = X[:16] ^ (15 if (code >> 6 & 1) ^ fx else 0); a = (code & 63) * 32 + (sy & 8) * 2 + (x & 8) + (sy & 7); b = 7 - (x & 7)
        d = (G[0x2000 + a] >> b & 1) * 2 + (G[0x2800 + a] >> b & 1); xx = left + X[:16]; ok = (d > 0) & (xx >= 0) & (xx < 256)
        line[xx[ok]] = (col & 7) * 4 + d[ok]
    return line
def scan(m, y, line): return draw(m, 255 - y, line)[::-1] if plain else draw(m, y, line)
def spr(m, y): return sprites(m, 255 - y if plain else y)
def draw(m, y, line):
    f = int(m[0x6500]); fx, fy, pri, bank, off = f & 1, f >> 1 & 1, f >> 2 & 1, f >> 5 & 1, f >> 6 & 1
    tx = X ^ (255 if fx else 0); c = tx >> 3; ty = ((y ^ (255 if fy else 0)) + m[0x400 + 2 * c].astype(int)) & 255
    q = m[(ty >> 3) * 32 + c].astype(int); a = (0x800 + (q & 127) * 8 if bank else q * 8) + (ty & 7); b = 7 - (tx & 7)
    ch = (G[a] >> b & 1) * 2 + (G[0x1000 + a] >> b & 1)
    if bank: ch = np.where((q > 127) & sp, ch, 0)
    dx = X ^ (0 if fx else 255); a = (y ^ (0 if fy else 255)) * 32 + (dx >> 3); b = dx & 7
    d = np.zeros(256, int) if off else sum((m[0x500 + 0x2000 * p + a] >> b & 1).astype(int) << p for p in range(3))
    r = np.where(ch > 0, PAL[(m[0x401 + 2 * c] & 7).astype(int) * 4 + ch], 0)
    r = np.where((d > 0) & ((ch == 0) | (not pri)), DOT[d], r); r = np.where(line > 0, PAL[line], r)
    if sp:
        for i in range(8):                   # the later one is in front
            sy, sx = 255 - int(m[0x4a0 + 2 * i]), 255 - int(m[0x4a1 + 2 * i])
            if sy ^ (255 if fy else 0) == y:
                s = ((sx + 8 * fx) & 255) - 4; r[max(s, 0):max(s + 4, 0)] = 0xffff00 if i > 1 else 0xffffff
    return r
blue = np.arange(256, dtype=np.uint8); blue[[0x4f, 0xa8, 0xf7]] = 0x52, 0xad, 0xff       # see test_video.py
def pack(x): x = x.astype(int); return (x[:, 0] << 16 | x[:, 1] << 8 | x[:, 2]).reshape(224, 256)
def pix(f): a = np.frombuffer(open(f, 'rb').read(), np.uint8).reshape(-1, 4)[:, 2::-1].copy(); a[:, 2] = blue[a[:, 2]]; return pack(a)
def mem(f): return np.frombuffer(open(f, 'rb').read(), np.uint8)[:0x6501].copy()
K = sorted(int(f[-9:-4]) for f in glob.glob(sim + '_*.ppm')); W = {}
for l in open(sim + '.wr'):
    k, v, h, a, d = l.split(); W.setdefault(int(k), []).append((((int(v) - 240) % 264) * 384 + int(h), int(a, 16), int(d, 16)))
turned = rules = same = n = exact = dots = near = 0; bad = []
for k in K:
    fm, fc = f'{cap}/f{k:05d}_ram.bin', f'{sim}_{k - 1:05d}.ram'
    if os.path.exists(fm):
        m = mem(fm); rules += all((draw(m, y, sprites(m, y)) == r).all() for y, r in zip(range(16, 240), pix(fm.replace('_ram', '_pix'))))
        c = mem(f'{sim}_{k:05d}.ram'); c[0x6500] &= 0x7f; m[0x6500] &= 0x7f; same += (c == m).all(); n += 1
    if not os.path.exists(fm) or not os.path.exists(fc): continue
    c = pack(np.frombuffer(open(f'{sim}_{k:05d}.ppm', 'rb').read()[-256 * 224 * 3:], np.uint8).reshape(-1, 3)); m = mem(fc); w = W.get(k - 1, []); i = 0; e = 0
    if plain: turned += (c == pack(np.frombuffer(open(f'{plain}_{k:05d}.ppm', 'rb').read()[-256 * 224 * 3:], np.uint8).reshape(-1, 3))[::-1, ::-1]).all()
    for y in range(16, 240):
        t0 = (y + 24) * 384
        while i < len(w) and w[i][0] < t0 - 130: m[w[i][1]] = w[i][2]; i += 1
        S = [spr(m, y)]
        while i < len(w) and w[i][0] < t0:
            m[w[i][1]] = w[i][2]; i += 1
            if 0x440 <= w[i - 1][1] < 0x480 or w[i - 1][1] == 0x6500: S.append(spr(m, y))
        seg = [(0, [scan(m, y, s) for s in S])]
        while i < len(w) and w[i][0] < t0 + 256: m[w[i][1]] = w[i][2]; seg.append((w[i][0] - t0, [scan(m, y, s) for s in S])); i += 1
        good = np.zeros(256, bool)
        for j, (a, r) in enumerate(seg):
            b = seg[j + 1][0] if j + 1 < len(seg) else 256; z = np.zeros(256, bool); z[max(a - 3, 0) if j else 0:b + 3] = True
            for q in r: good |= z & (q == c[y - 16])
        e += int((~good).sum())
        if (~good).any() and len(bad) < 20: bad.append((k, y, int((~good).sum())))
    dots += 57344; exact += e == 0; near += 1
print(f'rules draw {rules} of {n} MAME pictures; memory at the interrupt equal in {same} of {n}; every dot explained in {exact} of {near} core pictures')
if bad: print('not explained (picture, line, dots):', bad)
if plain: print(f'{turned} of {near} pictures are the picture without flip turned by 180 degrees; the rest changes while it is drawn')
