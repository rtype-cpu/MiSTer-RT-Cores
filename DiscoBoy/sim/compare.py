#!/usr/bin/env python3
"""compare.py <tb prefix> <mame prefix> <rom.bin> [picture.png] : saved numbers of one run.

MAME draws the whole picture at once at the end of the frame, the board draws it
line by line. When the program changes the screen meanwhile, the board shows part
of the old and part of the new picture. Such frames are counted as "mid-picture":
every pixel is the one of this MAME frame or of the one before or after. Where the
program changed several things of one pixel (tile, its colour, colour values), the
pixel is worked out again from MAME's memories of the two frames in all mixtures:
"mixed" frames are those where this gives every pixel. The rest is "other"."""
import sys, wave, gzip
import numpy as np
A, B = sys.argv[1:3]; W, H = 384, 240; Z = W * H * 4; R = 2048 * 2 + 2048 + 4096 + 4096 + 8192
class Pics:                       # pictures as 12 bit numbers, read one after the other
    def __init__(s, p): s.p = p; s.idx = np.loadtxt(p + '.idx', int, ndmin=1); s.rewind()
    def rewind(s): s.f = gzip.open(s.p + '.raw.gz'); s.n = -1; s.c = {}
    def next(s):
        d = s.f.read(Z)
        if len(d) < Z: return None
        x = np.frombuffer(d, '<u4').reshape(H, W); s.n += 1
        return (x >> 12 & 0xF00 | x >> 8 & 0xF0 | x >> 4 & 0xF).astype(np.uint16)
    def get(s, k):
        while s.n < k: v = s.next(); s.c[s.n] = v
        for q in [q for q in s.c if q < k - 6]: del s.c[q]
        return s.c[k]
def ram(p, mame):
    x = np.frombuffer(gzip.open(p + '.ram.gz').read(), np.uint8); x = x[:len(x) // R * R].reshape(-1, R)
    if mame:
        s = lambda u, v: np.concatenate([x[:, u:v:2], x[:, u + 1:v:2]], 1)
        x = np.concatenate([s(0, 4096), x[:, 4096:10240], s(10240, 14336), x[:, 14336:]], 1)
    return x
ma, mb = ram(A, 0), ram(B, 1)
rom = np.frombuffer(open(sys.argv[3], 'rb').read(), np.uint8)
BOARD = open(A + '.txt').read().find('picture 60.0') < 0
def sprites(r, bank):             # pens of the sprite layer, -1 where there is none
    o = np.full((H, W), -1); s = r[6144:10240].reshape(128, 32).astype(int)
    for c, at, y, x in s[126::-1, :4]:
        c += (at & 0xE0) << 3; y = ((y + 8) & 255) - 8; x += (at & 16) << 4
        if c >= 0x400: c = 0x400 + (c & 0x3FF) + bank * 0x400
        g = ~rom[0x50000 + c * 128:0x50000 + c * 128 + 128].reshape(2, 16, 2, 2)       # half, row, byte, plane pair
        for yy in range(16):
            if not 0 <= y + yy - 8 < H: continue
            for xx in range(16):
                if not 0 <= x + xx - 64 < W: continue
                l, h = g[xx >> 3, yy, xx >> 2 & 1]; q = 3 - (xx & 3)
                v = (h >> q & 1) << 3 | (h >> q + 4 & 1) << 2 | (l >> q & 1) << 1 | (l >> q + 4 & 1)
                if v != 15: o[y + yy - 8, x + xx - 64] = (at & 15) << 4 | v
    return o
def mixed(i, x, bad):             # how many of these pixels no mixture explains
    Y, X = np.nonzero(bad); left = np.ones(len(Y), bool); want = x[Y, X]; t = ((Y + 8) >> 3) * 64 + ((X + 64) >> 3); R2 = [mb[max(i - 1, 0)], mb[i]]
    banks = {int(r[14336 + 0x190D]) for r in R2}; tb = {q >> 6 for q in banks}
    lay = [sprites(R2[0], q)[Y, X] for q in {q >> 4 & 3 for q in banks}]
    C = [r[10240:12288].astype(int) | (r[12288:14336].astype(int) & 15) << 8 for r in R2]
    for m in (0, 0xF00, 0x0F0, 0x00F, 0xFF0, 0xF0F, 0x0FF, 0xFFF):       # the program fades blue, green and red one after the other
        c = C[0] & ~m | C[1] & m
        for s in lay: left &= ~((s >= 0) & (c[np.maximum(s, 0)] == want))
        for lo in R2:
            for hi in R2:
                n = lo[t].astype(int) | hi[2048 + t].astype(int) << 8; up = n >= 0x2000 if BOARD else n > 0x2000
                for q in tb:
                    ad = np.where(up, 0x130000 + ((n & 0x1FFF) + q * 0x2000) * 32, 0xF0000 + (n & 0x1FFF) * 32) + ((Y + 8) & 7) * 4; w = 7 - (X & 7)
                    v = 15 ^ ((rom[ad + 1] >> w & 1) << 3 | (rom[ad] >> w & 1) << 2 | (rom[ad + 3] >> w & 1) << 1 | (rom[ad + 2] >> w & 1))
                    for at in R2:
                        for s in lay: left &= ~((s < 0) & (c[(at[4096 + t].astype(int) & 127) << 4 | v] == want))
    return int(left.sum())
a, b = Pics(A), Pics(B)
def hashes(p):
    o = []
    while (x := p.next()) is not None: o.append(hash(x.tobytes()))
    p.rewind(); return o
ha, hb = hashes(a), hashes(b); ia, ib = a.idx, b.idx; n = min(len(ia), len(ib))
def equal(d): return sum(ha[ia[i]] == hb[ib[i + d]] for i in range(max(1, -d), min(n, len(ib) - d)))
off = max(range(-4, 5), key=lambda d: (equal(d), -abs(d)))
idx = [i for i in range(1, len(ia)) if 1 <= i + off < len(ib)]
pick = {idx[len(idx) * k // 6] for k in range(1, 6)}; show = []
eq = mid = mix = 0; rest = []
for i in idx:
    j = i + off
    if i in pick: show.append((a.get(ia[i]).copy(), b.get(ib[j]).copy()))
    if ha[ia[i]] == hb[ib[j]]: eq += 1; continue
    lo = max(j - 1, 0); m0 = b.get(ib[lo]); y = b.get(ib[j]); m1 = b.get(ib[min(j + 1, len(ib) - 1)]) ; x = a.get(ia[i])
    bad = (x != y) & (x != m0) & (x != m1); c = int(bad.sum())
    if c and i < min(len(mb), len(ma)):
        c = mixed(i, x, bad)
        if not c: mix += 1; continue
    if c:
        rest.append((i, c))
        if len(rest) == 1: show.append((x.copy(), y.copy()))
    else: mid += 1
print(f'  pictures: {len(idx)} frames, offset {off}, distinct {len(ha)}/{len(hb)}, equal {eq}, mid-picture {mid}, mixed {mix}, other {len(rest)} {rest[:8]}')
k = min(len(ma), len(mb), n)
for name, u, v in (('tile', 0, 4096), ('attribute', 4096, 6144), ('sprite', 6144, 10240), ('colour', 10240, 14336), ('work', 14336, R)):
    q = ma[1:k, u:v] != mb[1:k, u:v]
    if name == 'work': q[:, 0x1a00:0x1f80] = 0; q[:, 0x1ffd:] = 0      # stacks: the interrupt comes at another instruction of a waiting loop
    d = np.nonzero(q.any(1))[0]; w = np.nonzero(q.any(0))[0]
    print(f'  {name} memory: {k - 1 - len(d)} of {k - 1} equal' + (f', first {[(int(i) + 1, int(q[i].sum())) for i in d[:3]]} at ' + ' '.join(f'{z:04x}' for z in w[:10]) + (' ...' if len(w) > 10 else '') if len(d) else ''))
def writes(p, kind):
    r = [l.split() for l in open(p + '.log')]; return [(int(t[0]), t[2] + t[3]) for t in r if t[1] == kind]
for q in ('main', 'bank', 'adp', 'ym'):
    x, y = writes(A, q), writes(B, q); m = min(len(x), len(y)); s = next((i for i in range(m) if x[i][1] != y[i][1]), m)
    dt = [(x[i][0] - y[i][0]) / 48000 for i in range(s)]
    print(f'  {q} writes: first {s} of {m} equal, time difference {min(dt, default=0):.3f} to {max(dt, default=0):.3f} ms' + (f', then {[z[1] for z in x[s:s+4]]} for {[z[1] for z in y[s:s+4]]} in frame {x[s][0] // 800000}' if s < m else ''))
w = wave.open(B + '.wav'); y = np.frombuffer(w.readframes(w.getnframes()), '<i2').reshape(-1, w.getnchannels())[:, 0].astype(float)
x = np.fromfile(A + '.s16', '<i2').astype(float); m = min(len(x), len(y)); x, y = x[:m], y[:m]
def hp(v): c = np.cumsum(np.insert(np.pad(v, (480, 480), 'edge'), 0, 0)); return v - (c[961:] - c[:-961]) / 961
print(f'  sound: core peak {int(x.min())} to {int(x.max())}, mame {int(y.min())} to {int(y.max())}')
x, y = hp(x), hp(y)
if y.std() < 1: print(f'  sound: silent, core {x.std():.1f} mame {y.std():.1f}')
else:
    N = 1 << (2 * m - 1).bit_length(); c = np.fft.irfft(np.fft.rfft(y, N) * np.conj(np.fft.rfft(x, N)), N); c = np.concatenate([c[-4800:], c[:4800]]); o = int(np.argmax(c)) - 4800
    u, v = (x[:m - o], y[o:]) if o >= 0 else (x[-o:], y[:m + o])
    def sp(q):
        q = np.pad(q, (0, -len(q) % 4096)).reshape(-1, 4096) * np.hanning(4096); return np.abs(np.fft.rfft(q))[:, 2:1024]
    cr = lambda a, b: (a * b).sum() / np.sqrt((a * a).sum() * (b * b).sum())
    print(f'  sound: offset {o}, waveform {cr(u, v):.4f}, spectrum {cr(sp(u), sp(v)):.4f}, level mame/core {v.std() / u.std():.3f}')
if sys.argv[-1].endswith('.png'):
    from PIL import Image
    f = lambda q: np.rot90(np.stack([(q >> 8 & 15) * 17, (q >> 4 & 15) * 17, (q & 15) * 17], -1).astype(np.uint8), 1)
    Image.fromarray(np.vstack([np.hstack([f(s[k]) for s in show]) for k in (0, 1)])).save(sys.argv[-1])
