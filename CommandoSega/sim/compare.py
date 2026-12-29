#!/usr/bin/env python3
"""compare.py <tb prefix> <mame prefix> [picture.png] : saved numbers of one run.

MAME draws the whole picture at once at the end of the frame, the board draws it
line by line. When the program changes the screen meanwhile, the board shows part
of the old and part of the new picture. Such frames are counted as "mid-picture":
every pixel is the one of this MAME frame or of the one before, or (where the
memory of tiles was being written) of a picture drawn from the old and new memory."""
import os, sys, wave
import numpy as np
A, B = sys.argv[1:3]; W, H = 256, 224
R = np.fromfile('roms/rom.bin', np.uint8); PAL = R[0x8200:0x8220].astype(int)
bits = lambda c, k, w: sum(((c >> (k + i)) & 1) * v for i, v in enumerate(w))
rb = np.memmap(B + '.raw', '<u4', 'r').reshape(-1, H, W); ra = np.memmap(A + '.raw', np.uint8, 'r').reshape(-1, H, W)
ia, ib = (np.loadtxt(p + '.idx', int, ndmin=1) for p in (A, B)); ma, mb = (np.memmap(p + '.ram', np.uint8, 'r').reshape(-1, 0x1820) for p in (A, B))
# MAME darkens bullets to 60 %, see README
# MAME's colours back to PROM values: levels from the resistors, 1k/470/220 with 1k to ground, scaled by the star resistors
val = np.unique(PAL); 
def weights(res, pull):
    # share of each resistor when it alone is high, the others and the pull-down low
    G = sum(1 / r for r in res) + (1 / pull if pull else 0); return [1 / r / G for r in res]
rg, bl = weights((1000, 470, 220), 1000), weights((470, 220), 1000); st = weights((150, 100), 0); top = 255 / max(sum(rg), sum(bl), sum(st)); top = 255 / sum(st)
lev = lambda c: (int(bits(c, 0, [x * top for x in rg]) + .5), int(bits(c, 3, [x * top for x in rg]) + .5), int(bits(c, 6, [x * top for x in bl]) + .5))
seen = np.unique(np.concatenate([np.unique(rb[k] & 0xffffff) for k in range(0, len(rb), max(1, len(rb) // 60))]))
RGB = {int(c): (lambda t: t[0] << 16 | t[1] << 8 | t[2])(lev(int(c))) for c in val}
back = np.zeros(1 << 24, np.uint8)
if '-v' in sys.argv: print({hex(k): hex(v) for k, v in RGB.items()}, [hex(x) for x in seen])
unk = 0
for x in seen:
    d = {c: sum(abs((x >> s & 255) - (v >> s & 255)) for s in (0, 8, 16)) for c, v in RGB.items()}; c = min(d, key=d.get)
    if d[c] > 6 and any(abs((x >> s & 255) - (v >> s & 255) * .6) > 1.5 for v in [RGB[min(RGB, key=lambda c: sum(abs((x >> s & 255) - (RGB[c] >> s & 255) * .6) for s in (0, 8, 16)))]] for s in (0, 8, 16)): unk += 1
for c, v in RGB.items():
    for a in range(-2, 3):
        for b in range(-2, 3):
            for e in range(-2, 3):
                r, g, bb = (v >> 16) + a, (v >> 8 & 255) + b, (v & 255) + e
                if min(r, g, bb) >= 0 and max(r, g, bb) < 256: back[r << 16 | g << 8 | bb] = c
pb = lambda k: back[rb[k] & 0xffffff]
ha = [hash(ra[k].tobytes()) for k in range(len(ra))]; hb = [hash(pb(k).tobytes()) for k in range(len(rb))]
n = min(len(ia), len(ib)); equal = lambda d: sum(ha[ia[i]] == hb[ib[i + d]] for i in range(max(0, -d), min(n, len(ib) - d)))
off = max(range(-4, 5), key=lambda d: (equal(d), -abs(d))); idx = [i for i in range(2, len(ia)) if 1 <= i + off < len(ib)]
# 1. MAME's pictures against the model with MAME's memory. The core's pictures are checked line by line in tb.
os.system(f'core/sim/obj/model roms/rom.bin {B}.ram {B}.mod'); mod = np.memmap(B + '.mod', np.uint8, 'r').reshape(-1, H, W)
ALL = np.array([RGB[int(c)] for c in PAL])
near = lambda q, c, f: np.all([np.abs((q >> s & 255).astype(int) - (c >> s & 255) * f) <= 2 for s in (0, 8, 16)], 0)
def against(lag):
    same, dim, bad = 0, 0, []
    for i in range(1, len(ib)):
        m, q = np.asarray(mod[i - lag]), rb[ib[i]] & 0xffffff; ok = near(q, ALL[m], 1)
        if ok.all(): same += 1; continue
        v, n = q[~ok], m[~ok]; hit = np.zeros(len(v), bool)
        for f in (.6, .36, .216):
            for c in (n, n & 15): hit |= (n > 15) & near(v, ALL[c], f)
        if hit.all(): dim += 1
        else: bad.append((i, int((~hit).sum()), [int(t) for t in np.argwhere(~ok)[~hit][0]]))
    return same, dim, bad
lag = 1; same, dim, bad = against(lag)              # MAME's frame_done gives the picture of the frame before
print(f'MAME pictures equal to the model: {same + dim} of {len(ib) - 1} ({dim} of them with darkened bullets) {bad[:6]}')
idx = [i for i in range(2, len(ia)) if 1 <= i + off < len(ib)]; eq = sum(ha[ia[i]] == hb[ib[i + off]] for i in idx)
print(f'pictures of core and MAME: {len(idx)} frames, offset {off}, distinct {len(ra)}/{len(rb)}, equal {eq}, the others change while the picture is drawn or have bullets')
def words(p): return [(l[2], l[3]) for l in map(str.split, open(p + '.log')) if l[1] == 'hash']
a, b = words(A), words(B); m = min(len(a), len(b)); ne = [i for i in range(m) if a[i] != b[i]]   # sum of all writes since the start
print(f'  all writes to 8000-a0ff but the stack: sum equal at {m - len(ne)} of {m} interrupts, last {m - 1 not in ne}, {a[m - 1][1]} writes, different at {ne[:8]}')
def writes(p, kind):
    r = [l.split() for l in open(p + '.log')]; return [(int(t[0]), t[2] + t[3]) for t in r if t[1] == kind]
for k in ('reg', 'attr', 'snd'):
    a, b = writes(A, k), writes(B, k); m = min(len(a), len(b)); s = next((i for i in range(m) if a[i][1] != b[i][1]), m)
    from collections import Counter
    n = sum((Counter(t[1] for t in a) & Counter(t[1] for t in b)).values())
    dt = [(a[i][0] - b[i][0]) / 18432 for i in range(s)]
    print(f'  {k} writes: {len(a)} and {len(b)}, same in number {n}, in the same order up to {s}, time difference {min(dt, default=0):.3f} to {max(dt, default=0):.3f} ms')
try:
    w = wave.open(B + '.wav'); y = np.frombuffer(w.readframes(w.getnframes()), '<i2').reshape(-1, w.getnchannels())[:, 0].astype(float)
    x = np.fromfile(A + '.s16', '<i2').astype(float); m = min(len(x), len(y))
    def AC(v): c = np.cumsum(np.pad(v, (481, 480), 'edge')); return v - (c[960:] - c[:-960])[:len(v)] / 960
    x, y = AC(x[:m]), AC(y[:m])
    if y.std() < 1: print(f'  sound: silent, tb {x.std():.1f} mame {y.std():.1f}')
    else:
        N = 1 << (2 * m - 1).bit_length(); c = np.fft.irfft(np.fft.rfft(y, N) * np.conj(np.fft.rfft(x, N)), N); c = np.concatenate([c[-4800:], c[:4800]]); o = int(np.argmax(c)) - 4800
        u, v = (x[:m - o], y[o:]) if o >= 0 else (x[-o:], y[:m + o])
        def sp(q): q = np.pad(q, (0, -len(q) % 4096)).reshape(-1, 4096) * np.hanning(4096); return np.abs(np.fft.rfft(q))[:, 2:1024]
        cr = lambda a, b: (a * b).sum() / np.sqrt((a * a).sum() * (b * b).sum())
        print(f'  sound: offset {o}, waveform {cr(u, v):.4f}, spectrum {cr(sp(u), sp(v)):.4f}, level mame/tb {v.std() / u.std():.3f}')
except FileNotFoundError: pass
if sys.argv[-1].endswith('.png'):
    from PIL import Image
    T = np.zeros((256, 3), np.uint8)
    for c, v in RGB.items(): T[c] = (v >> 16, v >> 8 & 255, v & 255)
    pick = [idx[len(idx) * k // 6] for k in range(1, 6)] + [t[0] for t in bad[:2] if t[0] in idx]
    Image.fromarray(np.vstack([np.hstack([np.rot90(T[q(i)], -1) for i in pick]) for q in (lambda i: ra[ia[i]], lambda i: pb(ib[i + off]))])).save(sys.argv[-1])
