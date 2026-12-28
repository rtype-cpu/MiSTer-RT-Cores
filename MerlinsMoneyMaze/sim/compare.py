#!/usr/bin/env python3
"""compare.py <tb prefix> <mame prefix> <picture.png> : saved numbers of one run.
MAME draws the whole picture at line 240, the board line by line. "mid-picture": every dot is the one of this
MAME frame or of the one before or after."""
import sys, wave, os
import numpy as np
A, B, PNG = sys.argv[1:4]; W, H, RAM = 256, 224, 0x1800
pal = np.array([sum(c << s for c, s in zip((33*(i&1)+71*(i>>1&1)+151*(i>>2&1), 33*(i>>3&1)+71*(i>>4&1)+151*(i>>5&1), 71*(i>>6&1)+151*(i>>7&1)), (16, 8, 0))) for i in range(256)], np.uint32)
ma, mb = (np.memmap(p + '.ram', np.uint8, 'r').reshape(-1, RAM) for p in (A, B))
keep = np.ones(RAM, bool); keep[0x700:0x800] = False                         # stack
m = min(len(ma), len(mb)) - 3
same = lambda d: sum(np.array_equal(ma[i][keep], mb[i + d][keep]) for i in range(3, min(m, 900)))
off = max(range(-2, 3), key=lambda d: (same(d), -abs(d)))
R = {'battery RAM': (0, 0x700), 'character RAM': (0x800, 0x1000), 'object and work RAM': (0x1000, 0x1800)}; badf = {k: [] for k in R}; bad = np.zeros(RAM, int); n = 0
for i in range(max(0, -off), min(len(ma), len(mb) - off)):
    n += 1; d = (ma[i] != mb[i + off]) & keep
    if d.any():
        bad += d
        for k, (a, b) in R.items():
            if d[a:b].any(): badf[k].append(i)
name = lambda x: '%04x' % (x + (0x5000 if x < 0x800 else 0x7800 if x < 0x1000 else 0x8000))
print(f'memory: {n} frames, offset {off}: ' + ', '.join(f'{k} {n - len(v)} equal' for k, v in badf.items()))
for k, v in badf.items():
    a, b = R[k]
    if v: print(f'  {k}: first at frame {v[0]}, differs at ' + ' '.join(f'{name(x)}:{bad[x]}' for x in (np.nonzero(bad[a:b])[0] + a)[:16]))
def writes(p):
    f = 0; q = []
    for l in open(p + '.log'):
        t = l.split()
        if t[1] == 'frame': f = int(t[0])
        elif t[1] == 'psg': q.append((int(t[0]) - f, t[3]))
    return q
a, b = writes(A), writes(B); c = min(len(a), len(b)); s = next((i for i in range(c) if a[i][1] != b[i][1]), c); dt = [a[i][0] - b[i][0] for i in range(s)]
print(f'sound writes: first {s} of {len(a)}/{len(b)} equal, time in the frame differs by {min(dt, default=0)} to {max(dt, default=0)} processor clocks')
if os.path.getsize(A + '.raw'):
    ra = np.memmap(A + '.raw', np.uint8, 'r').reshape(-1, H, W); rb = np.memmap(B + '.raw', '<u4', 'r').reshape(-1, H, W); ia, ib = (np.loadtxt(p + '.idx', int, ndmin=1) for p in (A, B))
    pa = lambda k: pal[ra[k]]; pb = lambda k: rb[k] & 0xffffff
    chg = [i for i in range(3, min(len(ia), len(ib)) - 3) if ia[i] != ia[i - 1]][:150] or [5]
    good = lambda d: sum(np.array_equal(pa(ia[i]), pb(ib[i + d])) for i in chg)
    o = max(range(-2, 4), key=lambda d: (good(d), -abs(d))); idx = [i for i in range(1, len(ia)) if 1 <= i + o < len(ib) - 1]; memo = {}; eq = mid = 0; rest = []
    for i in idx:
        k = (ia[i], ib[i + o], ib[i + o - 1], ib[i + o + 1])
        if k not in memo:
            x = pa(k[0]); d = x != pb(k[1]); memo[k] = 0 if not d.any() else int((d & (x != pb(k[2])) & (x != pb(k[3]))).sum()) or -1
        c = memo[k]
        if c == 0: eq += 1
        elif c < 0: mid += 1
        else: rest.append((i, c))
    print(f'pictures: {len(idx)} frames, offset {o}, distinct {len(ra)}/{len(rb)}, equal {eq}, mid-picture {mid}, other {len(rest)} {rest[:6]}')
    from PIL import Image
    pick = [idx[len(idx) * k // 7] for k in range(1, 7)] + [i for i, _ in rest[:1]]
    f = lambda p: np.rot90(np.stack([p >> 16 & 255, p >> 8 & 255, p & 255], -1).astype(np.uint8), -1)
    Image.fromarray(np.vstack([np.hstack([f(pa(ia[i])) for i in pick]), np.hstack([f(pb(ib[i + o])) for i in pick])])).save(PNG)
if os.path.exists(B + '.wav') and os.path.getsize(A + '.s16'):
    w = wave.open(B + '.wav'); y = np.frombuffer(w.readframes(w.getnframes()), '<i2').reshape(-1, w.getnchannels())[:, 0].astype(float); x = np.fromfile(A + '.s16', '<i2').astype(float); c = min(len(x), len(y), 48000 * 60)
    AC = lambda v: v - np.convolve(np.pad(v, (480, 480), 'edge'), np.ones(961) / 961, 'valid')
    x, y = AC(x[:c]), AC(y[:c])
    if y.std() < 1: print(f'sound: silent, tb {x.std():.1f} mame {y.std():.1f}')
    else:
        N = 1 << (2 * c - 1).bit_length(); r = np.fft.irfft(np.fft.rfft(y, N) * np.conj(np.fft.rfft(x, N)), N); r = np.concatenate([r[-120:], r[:120]]); o = int(np.argmax(r)) - 120
        u, v = (x[:c - o], y[o:]) if o >= 0 else (x[-o:], y[:c + o])
        sp = lambda q: np.abs(np.fft.rfft(np.pad(q, (0, -len(q) % 4096)).reshape(-1, 4096) * np.hanning(4096)))[:, 2:1700]
        cr = lambda a, b: (a * b).sum() / np.sqrt((a * a).sum() * (b * b).sum())
        print(f'sound: offset {o} samples, waveform {cr(u, v):.4f}, spectrum {cr(sp(u), sp(v)):.4f}, level mame/tb {v.std() / max(u.std(), .01):.3f}')
