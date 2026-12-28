#!/usr/bin/env python3
"""compare.py <tb prefix> <mame prefix> <picture.png> [flip] : saved numbers of one run.

MAME draws the whole picture at once at the start of the blanking, the board draws it line by line.
Without still=1 a frame can show part of the old and part of the new picture ("mid-picture": every
pixel is the one of this MAME frame or of the one before)."""
import sys, wave
import numpy as np
from PIL import Image
A, B, PNG = sys.argv[1:4]; FLIP = 'flip' in sys.argv[4:]; W, H, RAM = 320, 224, 6400
def load(p):
    raw = np.memmap(p + '.raw', '<u4', 'r').reshape(-1, H, W)
    return raw, np.loadtxt(p + '.idx', int, ndmin=1), np.fromfile(p + '.ram', np.uint8).reshape(-1, RAM)
(ra, ia, ma), (rb, ib, mb) = load(A), load(B)
pa = lambda k: (ra[k][::-1, ::-1] if FLIP else ra[k]) & 0xffffff
pb = lambda k: rb[k] & 0xffffff
ha = [hash(pa(k).tobytes()) for k in range(len(ra))]; hb = [hash(pb(k).tobytes()) for k in range(len(rb))]
n = min(len(ia), len(ib))
def equal(d): return sum(ia[i] >= 0 and ib[i + d] >= 0 and ha[ia[i]] == hb[ib[i + d]] for i in range(max(0, -d), min(n, len(ib) - d)))
off = max(range(-3, 4), key=lambda d: (equal(d), -abs(d)))
idx = [i for i in range(1, len(ia)) if 1 <= i + off < len(ib) and ia[i] >= 0 and ib[i + off] >= 0]
mid, rest = 0, []
for i in idx:
    if ha[ia[i]] == hb[ib[i + off]]: continue
    x, y, z = pa(ia[i]), pb(ib[i + off]), pb(max(ib[i + off - 1], 0))
    c = int(((x != y) & (x != z)).sum())
    if c: rest.append((i, c))
    else: mid += 1
print(f'pictures: {len(idx)} frames, offset {off}, distinct {len(ra)}/{len(rb)}, equal {len(idx) - mid - len(rest)}, mid-picture {mid}, other {len(rest)} {rest[:6]}')
s = int(next((a[6:] for a in sys.argv if a.startswith('shift=')), 0))   # frame k of the core is frame k + s of MAME
if s: print(f'  own timing: the core is {s} frame ahead of MAME after the start; memory of the same frames of the game is compared')
m = min(len(ma), len(mb) - s); d = ma[:m] != mb[s:m + s]
for k, a, b, base in (('work memory', 0, 0x800, 0xc000), ('characters', 0x800, 0x1000, 0xd000), ('sprites', 0x1000, 0x1100, 0xd800), ('sound memory', 0x1100, 0x1900, 0x4000)):
    q = d[:, a:b]; f = np.nonzero(q.any(1))[0]; o = np.nonzero(q.any(0))[0] + base
    print(f'  {k}: {m - len(f)} of {m} frames equal' + (f', first at {f[0]}, differs at ' + ' '.join(f'{x:04x}' for x in o[:16]) if len(f) else ''))
def writes(p, kind):
    r = [l.split() for l in open(p + '.log')]; return [(int(t[0]), t[2] + t[3]) for t in r if t[1] == kind]
for k in ('reg', 'latch', 'ay'):
    a, b = writes(A, k), writes(B, k); m = min(len(a), len(b)); s = next((i for i in range(m) if a[i][1] != b[i][1]), m)
    dt = [(a[i][0] - b[i][0]) / 6 for i in range(s)]
    print(f'  {k} writes: first {s} of {len(a)}/{len(b)} equal, time difference {min(dt, default=0):.1f} to {max(dt, default=0):.1f} processor clocks')
try:
    w = wave.open(B + '.wav'); y = np.frombuffer(w.readframes(w.getnframes()), '<i2').reshape(-1, w.getnchannels())[:, 0].astype(float)
    x = np.fromfile(A + '.s16', '<i2').astype(float); m = min(len(x), len(y)); peak = x[:m].max()
    AC = lambda v: v - np.convolve(np.pad(v, (480, 480), 'edge'), np.ones(961) / 961, 'valid')
    x, y = AC(x[:m]), AC(y[:m])
    if y.std() < 1: print(f'  sound: silent, tb {x.std():.1f} mame {y.std():.1f}')
    else:
        N = 1 << (2 * m - 1).bit_length(); c = np.fft.irfft(np.fft.rfft(y, N) * np.conj(np.fft.rfft(x, N)), N); c = np.concatenate([c[-4800:], c[:4800]]); o = int(np.argmax(c)) - 4800
        u, v = (x[:m - o], y[o:]) if o >= 0 else (x[-o:], y[:m + o])
        def sp(q):
            q = np.pad(q, (0, -len(q) % 4096)).reshape(-1, 4096) * np.hanning(4096); return np.abs(np.fft.rfft(q))[:, 2:1024]
        cr = lambda a, b: (a * b).sum() / np.sqrt((a * a).sum() * (b * b).sum())
        print(f'  sound: offset {o}, waveform {cr(u, v):.4f}, spectrum {cr(sp(u), sp(v)):.4f}, level mame/tb {v.std() / u.std():.3f}, highest sample of the core {peak:.0f}')
except FileNotFoundError: pass
s = mb[:, 0x1000:0x1100].reshape(-1, 64, 4); on = s[:, :, 1] != 0
tall = np.array([16, 32, 64, 0])[s[:, :, 0] >> 3 & 3]; y = 256 - s[:, :, 1].astype(int); x = s[:, :, 3] * 2 + 52
print(f'  sprites used up to {on.sum(1).max()}, last one {np.nonzero(on.any(0))[0].max(initial=-1)}, below line 255 and past the end: {int((on & (y + tall > 272)).sum())}')
if True:
    pick = [idx[len(idx) * k // 7] for k in range(1, 7)] + [i for i, _ in rest[:1]]
    f = lambda q: np.rot90(np.stack([q >> 16 & 255, q >> 8 & 255, q & 255], -1).astype(np.uint8), -1)
    Image.fromarray(np.vstack([np.hstack([f(pa(ia[i])) for i in pick]), np.hstack([f(pb(ib[i + off])) for i in pick])])).save(PNG)
L = [int(v) for v in ma[:, 0x48]]; g = np.nonzero(ma[:, 0x10])[0]
lives = [(int(i), L[i]) for i in range(1, len(L)) if L[i] != L[i - 1]][:12]
vid = [l.split()[3] for l in open(A + '.log') if ' reg e800 ' in l]
print(f'  core: highest credit {ma[:, 1].max()}, in play {len(g)} frames, player 2 {int((ma[g, 0x11] & 1).sum())} frames, lives (frame, number) {lives}, turned picture {sum(int(v, 16) & 1 for v in vid)} of {len(vid)}')
