#!/usr/bin/env python3
"""check_board.py <tb prefix> <rom.bin> [flip=1] [every=n] : every picture of the core with its own rules against a separate model of
the picture (ROM descrambling written after MAME), made from the memory and the registers at the start of the blanking.
"mame": checks the model itself with a recording of MAME.
Places where the text changes during the picture are left out."""
import sys
import numpy as np
P, rom = sys.argv[1], np.fromfile(sys.argv[2], np.uint8); flip = 'flip=1' in sys.argv; mame = 'mame' in sys.argv; E = max([int(a[6:]) for a in sys.argv if a.startswith('every=')] + [1]); H, W = 224, 256
def bs(w, *b):
    r = np.zeros_like(w)
    for i, s in enumerate(b): r |= ((w >> s) & 1) << (len(b) - 1 - i)
    return r
def quad(byte, hi): return np.stack([(byte >> ((7 if hi else 3) - n)) & 1 for n in range(4)], -1)
a, b, c, d = rom[:0x80000].reshape(-1, 4).T.astype(np.uint32)
w1 = bs(a << 8 | d, 14, 12, 11, 9, 3, 2, 1, 0, 10, 15, 13, 8, 7, 6, 5, 4); w2 = bs(b << 8 | c, 3, 13, 15, 4, 12, 2, 5, 11, 14, 6, 1, 10, 8, 7, 9, 0)
buf = np.concatenate([w1 >> 8, w1 & 255, w2 >> 8, w2 & 255])
t = buf[bs(np.arange(0x80000, dtype=np.uint32), 18, 17, 16, 15, 14, 13, 12, 5, 4, 3, 2, 11, 10, 9, 8, 7, 6, 0, 1)].reshape(4, -1, 16, 4)
q = lambda k, hi: quad(t[k], hi).reshape(-1, 16, 16)
bgp, bgc = q(1, 1), q(2, 1) * 8 + q(2, 0) * 4 + q(3, 1) * 2 + q(3, 0)
j, k = rom[0x80000:0xC0000].reshape(-1, 2).T.astype(np.uint32); w = bs(j << 8 | k, 11, 5, 7, 12, 4, 10, 13, 3, 6, 14, 9, 2, 0, 15, 1, 8)
s0, s1 = [x.reshape(-1, 4, 4, 4).transpose(0, 1, 3, 2) for x in (w >> 8, w & 255)]       # sprite, rows by 4, row, quad
obj = (quad(s0, 1) * 8 + quad(s0, 0) * 4 + quad(s1, 1) * 2 + quad(s1, 0)).reshape(-1, 16, 16)
f, e = rom[0xE0000:0xE4000].reshape(-1, 2).T.astype(np.uint32); w = bs(f << 8 | e, 9, 12, 7, 3, 8, 13, 6, 2, 11, 14, 1, 5, 10, 15, 4, 0)
cb = np.stack([w >> 8, w & 255])[:, bs(np.arange(0x2000, dtype=np.uint32), 12, 11, 10, 9, 8, 7, 6, 2, 3, 1, 0, 5, 4)].reshape(2, 512, 8, 2)
q = lambda k, hi: quad(cb[k], hi).reshape(-1, 8, 8)
chars = q(0, 1) * 8 + q(0, 0) * 4 + q(1, 1) * 2 + q(1, 0)
code, attr = [rom[i:i + 0x4000].reshape(-1, 16, 8).transpose(1, 0, 2).reshape(16, -1).astype(int) for i in (0xD8000, 0xDC000)]
prom = rom[0xE6000:0xE6800].reshape(8, 256).astype(int); rgb = prom[0] * 17 << 16 | prom[1] * 17 << 8 | prom[2] * 17
yy, xx = np.mgrid[16:240, 0:256]
ram = np.memmap(P + '.ram', np.uint8, 'r'); ram = ram[:len(ram) // 0x5000 * 0x5000].reshape(-1, 0x5000)
raw = np.memmap(P + '.raw', '<u4', 'r'); raw = raw[:len(raw) // (H * W) * H * W].reshape(-1, H, W); idx = np.loadtxt(P + '.idx', int)
# registers at each frame mark
st, reg = [], {'k': 1, 'hi': 0, 'lo': 0, 'c': 0, 'b': 0}
for l in open(P + '.log'):
    if ' frame ' in l: st.append(dict(reg)); continue
    if ' reset ' in l: reg = {'k': 1, 'hi': 0, 'lo': 0, 'c': 0, 'b': 0}
    if ' reg ' not in l: continue
    _, _, ad, v = l.split(); ad, v = int(ad, 16), int(v, 16)
    if ad < 0xD808:
        n = ((ad >> 1 & 3) - (reg.get('ctrl', 0x80) >> 6 & 2) - (reg.get('ctrl', 0x80) >> 4 & 1)) & 3
        if n == 0: reg['ctrl'] = v
        if n == 1: reg['hi'] = v
        if n == 2: reg['lo'] = v
    if ad == 0xD80A: reg['c'] = v
    if ad == 0xD80C: reg['b'] = v
def draw(m, r):
    sc = ((r['hi'] & 3) << 12 | (r['hi'] & 0xF0) << 4 | (r['lo'] << 1 & 0xFE) | r['lo'] >> 7) & 0x3FFF; on = 11 if mame else r['c']
    mx = xx + sc & 0x3FFF; at = attr[yy >> 4, mx >> 4]; n = (at & 7) << 8 | code[yy >> 4, mx >> 4]
    out = prom[4][(at >> 4) * 16 + bgc[n, yy & 15, mx & 15]] & 63 if on & 2 else np.full((H, W), -1); front = (bgp[n, yy & 15, mx & 15] == 1) & (on & 2 != 0)
    if on & 1:
        for i in range(0x3CE0, 0x1FE0, -0x20):
            n, a, y, x = [int(v) for v in m[i:i + 4]]
            if not (y or x) or y < 1: continue
            x -= (a & 0x40) << 2; p = obj[(r['b'] & 7) << 8 | n]; p = p[::-1] if a & 0x80 else p; p = prom[5][(a & 15) * 16 + p]
            for l in range(16):
                if 16 <= y + l < 240:
                    for c in range(max(0, -x), min(16, 256 - x)):
                        if not p[l, c] & 0x40 and not front[y + l - 16, x + c]: out[y + l - 16, x + c] = 0x40 | p[l, c] & 63
    if on & 8:
        tx = m[0x4000:].reshape(32, 32, 4).astype(int); n, a = tx[yy >> 3, xx >> 3, 0], tx[yy >> 3, xx >> 3, 2]
        p = prom[3][(a & 7) * 16 + chars[(a & 8) << 5 | n, yy & 7, xx & 7]]; out = np.where(p & 0x40, out, 0x80 | p & 63)
    return np.where(out < 0, 0, rgb[out])
good = tot = 0; bad = []; seen = set()
for i in range(3, min(len(st), len(ram), len(idx))):
    if idx[i] >= len(raw): break
    if i % E: continue
    m = ram[i - 1]; r = st[i - 1]; key = hash((m[0x2000:0x3D00].tobytes(), m[0x4000:].tobytes(), str(r), int(idx[i])))
    if key in seen: continue
    seen.add(key); tot += 1
    same = np.repeat(np.repeat((m[0x4000:].reshape(32, 32, 4)[..., ::2] == ram[i][0x4000:].reshape(32, 32, 4)[..., ::2]).all(-1), 8, 0), 8, 1)[16:240]
    want = draw(m, r); 
    if flip != bool(r['c'] & 4 and not mame): want, same = want[::-1, ::-1], same[::-1, ::-1]
    diff = int((((raw[idx[i]] & 0xFFFFFF) != want) & same).sum())
    if diff:
        bad.append((i, diff))
        if len(bad) == 1: np.save(P + '_bad.npy', np.stack([raw[idx[i]] & 0xFFFFFF, want]))
    else: good += 1
print(f'own picture rules: {tot} different pictures checked, {good} equal, {len(bad)} not {bad[:10]}')
