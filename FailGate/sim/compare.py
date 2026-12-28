#!/usr/bin/env python3
"""compare.py <tb prefix> <mame prefix> [picture.png] : the core built with the rules of MAME against MAME.
Both draw the whole picture from the memory at the start of the blanking, so pictures must be equal."""
import sys, wave
import numpy as np
A, B = sys.argv[1:3]; W, H, R = 256, 224, 0xA00 + 0x10 + 0x2000
def load(p):
    return np.memmap(p + '.raw', '<u4', 'r').reshape(-1, H, W), np.loadtxt(p + '.idx', int, ndmin=1), np.memmap(p + '.ram', np.uint8, 'r').reshape(-1, R)
(ra, ia, ma), (rb, ib, mb) = load(A), load(B)
M = 0xffffff
ha = [hash((q & M).tobytes()) for q in ra]; hb = [hash((q & M).tobytes()) for q in rb]
n = min(len(ia), len(ib))
def equal(d): return sum(ha[ia[i]] == hb[ib[i + d]] for i in range(max(0, -d), min(n, n - d)))
off = max(range(-3, 4), key=lambda d: (equal(d), -abs(d)))
idx = [i for i in range(2, n) if 0 <= i + off < n]
bad = [(i, int(((ra[ia[i]] ^ rb[ib[i + off]]) & M != 0).sum())) for i in idx if ha[ia[i]] != hb[ib[i + off]]]
# MAME gives the last drawn picture with the colours of this moment. So where a picture differs, the pairs of
# colours must be the old and the new value of one place in the colour memory.
def cols(r): c, e = r[0x800:0x900].astype(int), r[0x900:0xa00].astype(int) & 15; return (c & 15) * 17 << 16 | (c >> 4) * 17 << 8 | e * 17
def step(i):
    a, b = (ra[ia[i]] & M).ravel(), (rb[ib[i + off]] & M).ravel()
    return set(zip(a.tolist(), b.tolist())) <= set(zip(cols(ma[i - 1]).tolist(), cols(mb[i + off]).tolist())) | {(0, 0)}
real = [q for q in bad if not step(q[0])]
print(f'pictures: {len(idx)} frames, offset {off}, distinct {len(ra)}/{len(rb)}, equal {len(idx) - len(bad)}, equal with the colour change of that moment {len(bad) - len(real)}, different {len(real)} {real[:8]}')
bad = real or bad
for k, a, b in (('text', 0, 0x800), ('colours', 0x800, 0xa00), ('work', 0xa10, 0x2810), ('sprites', 0x2810, 0x2a10)):
    d = (ma[:n, a:b] != mb[:n, a:b]); f = np.flatnonzero(d.any(1)); w = np.flatnonzero(d.any(0))
    base = {'work': 0xe000}.get(k, 0)
    print(f'  {k} memory: {n - len(f)} of {n} equal, first differences in frames {f[:6].tolist()}, at', ' '.join(f'{base + int(x):04x}' for x in w[:10]), f'({len(w)} places)' if len(w) else '')
def writes(p):
    r = {}
    for l in open(p + '.log'):
        t, k, a, d = l.split()
        if k != 'frame': r.setdefault(k, []).append((int(t), a + d))
    return r
wa, wb = writes(A), writes(B)
for k in ('reg', 'cmd', 'ym', 'ans', 'cnt'):
    a, b = wa.get(k, []), wb.get(k, []); m = min(len(a), len(b)); s = next((i for i in range(m) if a[i][1] != b[i][1]), m)
    dt = [(a[i][0] - b[i][0]) / 6000 for i in range(s)]
    print(f'  {k} writes: first {s} of {len(a)}/{len(b)} equal, {sum(x[1] != y[1] for x, y in zip(a, b))} in another order, same writes {sorted(x[1] for x in a) == sorted(y[1] for y in b)}, time difference {min(dt, default=0):.4f} to {max(dt, default=0):.4f} ms')
try:
    w = wave.open(B + '.wav'); y = np.frombuffer(w.readframes(w.getnframes()), '<i2').reshape(-1, w.getnchannels())[:, 0].astype(float)
    x = np.fromfile(A + '.s16', '<i2').astype(float); m = min(len(x), len(y)); x, y = x[:m] - x[:m].mean(), y[:m] - y[:m].mean()
    if y.std() < 1: print(f'  sound: silent, core {x.std():.1f} mame {y.std():.1f}')
    else:
        N = 1 << (2 * m - 1).bit_length(); c = np.fft.irfft(np.fft.rfft(y, N) * np.conj(np.fft.rfft(x, N)), N); c = np.concatenate([c[-4800:], c[:4800]]); o = int(np.argmax(c)) - 4800
        u, v = (x[:m - o], y[o:]) if o >= 0 else (x[-o:], y[:m + o])
        def sp(q):
            q = np.pad(q, (0, -len(q) % 4096)).reshape(-1, 4096) * np.hanning(4096); return np.abs(np.fft.rfft(q))[:, 2:1024]
        cr = lambda a, b: (a * b).sum() / np.sqrt((a * a).sum() * (b * b).sum())
        print(f'  sound: offset {o}, waveform {cr(u, v):.4f}, spectrum {cr(sp(u), sp(v)):.4f}, level mame/core {v.std() / u.std():.3f}, highest core {np.abs(x).max():.0f}')
except FileNotFoundError: pass
from PIL import Image
pick = [idx[len(idx) * k // 7] for k in range(1, 6)] + [i for i, _ in bad[:2]]
f = lambda q: np.rot90(np.stack([q >> 16 & 255, q >> 8 & 255, q & 255], -1).astype(np.uint8), 1)
Image.fromarray(np.vstack([np.hstack([f(ra[ia[i]]) for i in pick]), np.hstack([f(rb[ib[i + off]]) for i in pick])])).save(A.rsplit('/', 1)[0] + '/pic.png')
