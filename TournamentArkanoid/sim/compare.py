#!/usr/bin/env python3
"""compare.py <tb prefix> <mame prefix> <picture.png> [frame at which tb started from a saved state] :
without a number from frame 640 on: before that the game tests itself. MAME runs the two processors in
slices of 1/6000 s, so there the talks between them take 141 frames longer than on the board.
 saved numbers of one run.

MAME draws a whole picture at once at the start of the blanking,
the board line by line, so a frame can show part of the old and part of the new picture
("mid-picture": every pixel is the one of this MAME frame or of the one before)."""
import sys, wave, os
import numpy as np
A, B, PNG = sys.argv[1:4]; L = int(sys.argv[4]) if len(sys.argv) > 4 else 0; F = 2 if L else 640; W, H, RAM = 256, 224, 0x1880
ma, mb = (np.memmap(p + '.ram', np.uint8, 'r').reshape(-1, RAM) for p in (A, B))
R = {'work memory': (0, 0x7c0), 'picture memory': (0x800, 0x1800), 'microcontroller': (0x1810, 0x1860)}   # without the stacks
def key(m): return np.concatenate([m[:, :0x7c0], m[:, 0x800:0x1800]], 1)
hb = {}
for i in range(len(mb)): hb.setdefault(key(mb[i:i + 1]).tobytes(), []).append(i)
votes = {}
for i in range(F, len(ma)):
    q = hb.get(key(ma[i:i + 1]).tobytes(), [])
    if len(q) == 1: votes[q[0] - i] = votes.get(q[0] - i, 0) + 1       # only frames that MAME shows once
off = max(votes, key=lambda d: (votes[d], -abs(d))) if votes else 141 + L
print('offsets of the frames (offset: frames):', {k - L: v for k, v in sorted(votes.items(), key=lambda x: -x[1])[:6]})
bad = {r: np.zeros(b - a, bool) for r, (a, b) in R.items()}; badf = {r: [] for r in R}; n = 0
for i in range(max(F, -off), min(len(ma), len(mb) - off)):
    n += 1
    for r, (a, b) in R.items():
        d = ma[i][a:b] != mb[i + off][a:b]
        if d.any(): badf[r].append(i); bad[r] |= d
print(f'memory: {n} frames, offset {off - L}, from {F + L} on: ' + ', '.join(f'{r} {n - len(v)} equal' for r, v in badf.items()))
adr = lambda x: f'{x + 0xc000:04x}' if x < 0x800 else f'{x - 0x800 + 0xe000:04x}' if x < 0x1800 else f'{x - 0x1800:02x}'
for r, v in badf.items():
    if v: print(f'  {r}: first at frame {v[0]}, differs at ' + ' '.join(adr(x + R[r][0]) for x in np.nonzero(bad[r])[0][:20]))
def writes(p, kind, first=0):
    f = 0; q = []; n = -1
    for l in open(p + '.log'):
        t = l.split()
        if t[1] == 'frame': f = int(t[0]); n += 1
        elif t[1] == kind and n >= first: q.append((int(t[0]) - f, t[2] + t[3]))
    return q
for r in ('ym', 'ctl', 'mcu', 'open'):
    a, b = writes(A, r, F), writes(B, r, F + off); c = min(len(a), len(b)); s = next((i for i in range(c) if a[i][1] != b[i][1]), c)
    dt = [a[i][0] - b[i][0] for i in range(s)]
    print(f'  {r}: first {s} of {len(a)}/{len(b)} equal, time in the frame differs by {min(dt, default=0)} to {max(dt, default=0)} processor clocks')
if os.path.getsize(A + '.raw'):
    ra, rb = (np.memmap(p + '.raw', '<u4', 'r').reshape(-1, H, W) for p in (A, B)); ia, ib = (np.loadtxt(p + '.idx', int, ndmin=1) for p in (A, B))
    qa = lambda k: ra[k] & 0xffffff
    qb = lambda k: rb[k] & 0xffffff
    chg = [i for i in range(F + 3, len(ia) - 3) if ia[i] != ia[i - 1] and 3 <= i + off < len(ib) - 3][:150]
    good = lambda d: sum(np.array_equal(qa(ia[i]), qb(ib[i + d])) for i in chg)
    o = max(range(off - 2, off + 3), key=lambda d: (good(d), -abs(d - off))); idx = [i for i in range(F, len(ia)) if 1 <= i + o < len(ib)]; memo = {}; eq = mid = 0; rest = []
    for i in idx:
        k = (ia[i], ib[i + o], ib[i + o - 1])
        if k not in memo:
            x, y = qa(k[0]), qb(k[1]); d = x != y; c = 0
            if d.any(): c = int((d & (x != qb(k[2]))).sum()) or -1
            memo[k] = c
        c = memo[k]
        if c == 0: eq += 1
        elif c < 0: mid += 1
        else: rest.append((i, c))
    # the others: is each pixel the one of a MAME picture up to 2 before or 1 after? What is left is shown with its place
    near = 0; left = []
    for i, c in rest:
        if not 2 <= i + o < len(ib) - 1: continue
        x = qa(ia[i]); d = np.ones((H, W), bool)
        for k in (-2, -1, 0, 1): d &= x != qb(ib[i + o + k])
        if d.any():
            yy, xx = np.nonzero(d); y = qb(ib[i + o]); left.append((i, int(d.sum()), f'y {yy.min()}-{yy.max()} x {xx.min()}-{xx.max()} {x[yy[0], xx[0]]:06x}/{y[yy[0], xx[0]]:06x}'))
        else: near += 1
    print(f'pictures: {len(idx)} frames, offset {o - L}, distinct {len(ra)}/{len(rb)}, equal {eq}, mid-picture {mid}, other {len(rest)} {rest[:6]}')
    print(f'  of the others {near} are made of pixels of MAME pictures up to 2 before or 1 after, left {len(left)}: {left[:10]}')
    from PIL import Image
    pick = [idx[len(idx) * k // 7] for k in range(1, 7)] + [i for i, _ in rest[:1]]
    f = lambda p: np.rot90(np.stack([p >> 16 & 255, p >> 8 & 255, p & 255], -1).astype(np.uint8), 3)
    Image.fromarray(np.vstack([np.hstack([f(ra[ia[i]]) for i in pick]), np.hstack([f(rb[ib[i + o]]) for i in pick])])).save(PNG)
if os.path.exists(B + '.wav'):
    w = wave.open(B + '.wav'); y = np.frombuffer(w.readframes(w.getnframes()), '<i2').reshape(-1, w.getnchannels())[:, 0].astype(float)
    x = np.fromfile(A + '.s16', '<i2').astype(float); T = 48000 / 59.18561; y = y[round((F + off) * T):]; x = x[round(F * T):]; c = min(len(x), len(y), 48000 * 90)
    AC = lambda v: v - np.convolve(np.pad(v, (480, 480), 'edge'), np.ones(961) / 961, 'valid')
    x, y = AC(x[:c]), AC(y[:c])
    if y.std() < 1: print(f'sound: silent, tb {x.std():.1f} mame {y.std():.1f}')
    else:
        N = 1 << (2 * c - 1).bit_length(); r = np.fft.irfft(np.fft.rfft(y, N) * np.conj(np.fft.rfft(x, N)), N); r = np.concatenate([r[-4800:], r[:4800]]); o = int(np.argmax(r)) - 4800
        u, v = (x[:c - o], y[o:]) if o >= 0 else (x[-o:], y[:c + o])
        def sp(q):
            q = np.pad(q, (0, -len(q) % 4096)).reshape(-1, 4096) * np.hanning(4096); return np.abs(np.fft.rfft(q))[:, 2:1700]
        cr = lambda a, b: (a * b).sum() / np.sqrt((a * a).sum() * (b * b).sum())
        print(f'sound: offset {o} samples, waveform {cr(u, v):.4f}, spectrum {cr(sp(u), sp(v)):.4f}, level mame/tb {v.std() / u.std():.3f}')
