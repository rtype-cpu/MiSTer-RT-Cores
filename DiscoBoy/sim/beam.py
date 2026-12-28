#!/usr/bin/env python3
"""beam.py <tb prefix> <mame prefix> <rom.bin> : checks the pictures that are not equal to MAME's.

MAME draws a picture at one moment, the board line by line. Here MAME's own writes
to the picture memories (mame_writes.lua) are put on the board's time: every dot is
worked out from what MAME's program had written when the beam (for the tiles, the
fetch one line ahead) was there. A dot is right if it has that colour, all the writes
being up to D clocks (48 MHz, 4th argument, normal 24) earlier or later together: the
interrupt can hit another instruction of a waiting loop, after which the program runs
up to one round of the loop earlier or later. For runs with MAME's timing (640 x 250, 5 clocks).
"beam.py <tb prefix> own <rom.bin> 24 [flip] [shorten=1|2]" checks a run with the board's timing (512 x 264, 6 clocks)
against the core's own writes (made with wr=1): every picture is worked out in full."""
import sys, gzip
import numpy as np
sys_argv = sys.argv; A, B, ROM = sys.argv[1:4]; OWN = B == 'own'; FLIP = 'flip' in sys.argv; SHORT = next((int(x[8:]) for x in sys.argv if x.startswith('shorten=')), 0); PD, TOP = (6, 24) if OWN else (5, 10); W, H = 384, 240; Z = W * H * 4; LN = 3072 if OWN else 3200; D = int(sys.argv[4]) if len(sys.argv) > 4 else 24; TOL = (0, -24, 24); FAR = sorted(range(-D, D + 1, 24), key=abs)
rom = ~np.frombuffer(open(ROM, 'rb').read(), np.uint8)
def bits(b): return (b[..., None] >> np.arange(7, -1, -1)) & 1
t = rom[0xF0000:0x230000].reshape(-1, 8, 4); TILE = (bits(t[..., 1]) << 3 | bits(t[..., 0]) << 2 | bits(t[..., 3]) << 1 | bits(t[..., 2])).astype(np.uint8)
g = rom[0x50000:0xF0000].reshape(-1, 2, 16, 2, 2)                                # half, row, byte, plane pair
def nib(b, s): return (b[..., None] >> (np.arange(3, -1, -1) + s)) & 1
l, h = g[..., 0], g[..., 1]; OBJ = (nib(h, 0) << 3 | nib(h, 4) << 2 | nib(l, 0) << 1 | nib(l, 4)).astype(np.uint8)   # code, half, row, byte, 4
OBJ = OBJ.transpose(0, 2, 1, 3, 4).reshape(-1, 16, 16)
r = np.frombuffer(gzip.open((A if OWN else B) + '.wr.gz').read(), np.dtype([('t', '<u8'), ('a', '<u2'), ('d', '<u2')]))
key = r['a'].astype(np.int64) << 40 | r['t'].astype(np.int64); o = np.argsort(key, kind='stable'); key = key[o]; dat = r['d'][o].astype(np.int64)
def at(a, t):                     # value of address a at time t
    a = np.asarray(a, np.int64); k = np.searchsorted(key, a << 40 | np.maximum(np.asarray(t, np.int64), 0), 'right') - 1
    ok = (k >= 0) & (key[np.maximum(k, 0)] >> 40 == a); return np.where(ok, dat[np.maximum(k, 0)], 0)
class Pics:
    def __init__(s, p): s.idx = np.loadtxt(p + '.idx', int, ndmin=1); s.f = gzip.open(p + '.raw.gz'); s.n = -1
    def get(s, k):
        while s.n < k: s.d = s.f.read(Z); s.n += 1
        x = np.frombuffer(s.d, '<u4').reshape(H, W); return (x >> 12 & 0xF00 | x >> 8 & 0xF0 | x >> 4 & 0xF).astype(np.int64)
def sprites(S, bank=None):
    o = np.full((H + 32, W + 160 + 64), -1); n = np.arange(127)
    b = [at(0x3000 + n * 32 + k, S + 8 * n + 2 * k) for k in range(4)]
    if bank is None: bank = int(at(0x4001, S)) >> 4 & 3
    for c, a, y, x in list(zip(*b))[::-1]:
        c += (a & 0xE0) << 3; y = ((y + 8) & 255) - 8; x += (a & 16) << 4
        if c >= 0x400: c = 0x400 + (c & 0x3FF) + bank * 0x400
        q = OBJ[c]; s = o[y + 8:y + 24, x:x + 16]; m = (q != 15)[:, :s.shape[1]]; s[m] = ((a & 15) << 4 | q)[:, :s.shape[1]][m]
    return o[16:16 + H, 64:64 + W]
S = [int(l.split()[0]) for l in open(A + '.log') if ' frame ' in l]
a, b = Pics(A), Pics(A if OWN else B); n = min(len(a.idx), len(b.idx)); eq = good = 0; rest = []; used = np.zeros(2, int)
for i in range(1, n):
    x, y = a.get(a.idx[i]), b.get(b.idx[i]); Y, X = np.nonzero(x != (-1 if OWN else y))
    if not len(Y): eq += 1; continue
    want = x[Y, X]; left = np.ones(len(Y), bool); T0 = S[i - 1] + (TOP + Y) * LN; SX = X
    if FLIP: Y, X = 239 - Y, 383 - X
    lays = [sprites(S[i - 1] + d)[Y, X] for d in TOL]
    if OWN:                       # the sprite pictures follow port 01 at once, line by line (fetched during the line before)
        q = {int(k): sprites(S[i - 1], int(k))[Y, X] for k in np.unique(at(0x4001, np.stack([T0 - LN, T0])) >> 4 & 3)}
        lays = [np.choose(np.searchsorted(sorted(q), at(0x4001, T0 + e) >> 4 & 3), [q[k] for k in sorted(q)]) for e in (-LN, 0)]
    ta = ((Y + 8) >> 3) * 64 + ((X + 64) >> 3); tf = T0 - LN + (9 + (X >> 3)) * 8 + 4; tp = T0 + (SX * PD if not SHORT else (72 * SHORT + SX * (48 - 3 * SHORT) / 8).astype(int)) + 4
    for d in FAR:
        lo, hi, att = at(0x2000 + ta * 2, tf + d), at(0x2001 + ta * 2, tf + d), at(0x1000 + ta, tf + d) & 127
        c = lo | hi << 8; q = at(0x4001, tf + d) >> 6 & 3
        u = np.where(c >= 0x2000 + (not OWN), 0x2000 + q * 0x2000 + (c & 0x1FFF), c & 0x1FFF); pen = att << 4 | TILE[u, (Y + 8) & 7, X & 7]
        for s in lays:
            p = np.where(s >= 0, s, pen)
            for e in ((d,) if D > 24 else TOL): left &= (at(p * 2, tp + e) | (at(p * 2 + 1, tp + e) & 15) << 8) != want
        if not left.any(): break
    if left.any(): rest.append((i, int(left.sum()), [(int(Y[j]), int(X[j])) for j in np.nonzero(left)[0][:3]]))
    else: good += 1
print(f'{A}: {n - 1} pictures, equal {eq}, right with {"the core" if OWN else "MAME"}\'s writes at the time of the beam {good}, not right {len(rest)} {rest[:12]}')
