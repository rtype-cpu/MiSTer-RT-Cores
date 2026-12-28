#!/usr/bin/env python3
"""compare.py <tb prefix> <mame prefix> <colours of MAME> [picture.png] [nosound] : saved numbers of one run.
The pictures are compared by the colour number of each dot, looked up in MAME's table."""
import sys, wave, os
import numpy as np
A, B, PAL = sys.argv[1:4]; O = sys.argv[4:]; W, H, RAM = 256, 224, 4096
ma, mb = (np.memmap(p + '.ram', np.uint8, 'r').reshape(-1, RAM) for p in (A, B))
n = min(len(ma), len(mb)); off = max(range(-1, 3), key=lambda d: (sum(np.array_equal(ma[i], mb[i + d]) for i in range(3, min(n - 3, 600))), -abs(d)))
R = {'objects': (0, 0x400), 'RAM 1600': (0x600, 0x800), 'characters': (0x800, 0xc00), 'RAM 1c00': (0xc00, 0xf80)}; badf = {k: [] for k in R}; bad = np.zeros(RAM, int); N = late = 0
for i in range(max(0, -off), min(len(ma), len(mb) - off)):
    N += 1; d = ma[i] != mb[i + off]
    if d.any():
        bad += d; m0, m1 = (mb[min(max(i + off + z, 0), len(mb) - 1)] for z in (-1, 1)); late += int((d & ((ma[i] == m0) | (ma[i] == m1))).sum())
        for k, (a, b) in R.items():
            if d[a:b].any(): badf[k].append(i)
print(f'memory: {N} frames, offset {off}: ' + ', '.join(f'{k} {N - len(v)} equal' for k, v in badf.items()))
print(f'  {bad.sum()} bytes differ, {late} of them have the value MAME has one frame before or after')
for k, v in badf.items():
    a, b = R[k]
    if v: print(f'  {k}: frames {v[:8]}, last {v[-1]}, at ' + ' '.join(f'{x + 0x1000:04x}:{bad[x]}' for x in np.nonzero(bad[a:b])[0][:16] + a))
def writes(p, kind):
    f = 0; q = []; last = 0
    for l in open(p + '.log'):
        t = l.split()
        if t[1] == 'frame': f += 1; last = int(t[0])
        elif t[1] == kind: q.append((int(t[0]) - last, f, t[2] + ' ' + t[3]))
    return q
for k in ('sn', 'reg', 'dma'):
    a, b = writes(A, k), writes(B, k); c = min(len(a), len(b)); s = next((i for i in range(c) if a[i][2] != b[i][2]), c)
    dt = [a[i][0] - b[i][0] for i in range(s) if a[i][1] == b[i][1] + (-off)]
    print(f'  {k} writes: first {s} of {len(a)}/{len(b)} equal, {len(dt)} in the same frame, time differs by {min(dt, default=0)} to {max(dt, default=0)} clocks of 3.072 MHz')
if os.path.getsize(A + '.raw'):
    pal = np.array([int(x, 16) for x in open(PAL)], '<u4')
    ra, rb = (np.memmap(p + '.raw', '<u4', 'r').reshape(-1, H, W) for p in (A, B)); ia, ib = (np.loadtxt(p + '.idx', int, ndmin=1) for p in (A, B))
    if os.getenv('TURN') == '1': ra = ra[:, ::-1, ::-1]      # the added turn: must be an exact half turn
    f = lambda k: pal[ra[k] >> 24]; g = lambda k: rb[k] & 0xffffff
    chg = [i for i in range(3, min(len(ia), len(ib)) - 3) if ia[i] != ia[i - 1]][:100]
    o = max(range(-2, 4), key=lambda d: (sum(np.array_equal(f(ia[i]), g(ib[i + d])) for i in chg), -abs(d))); idx = [i for i in range(1, len(ia)) if 0 <= i + o < len(ib)]; memo = {}; eq = 0; rest = []; dots = 0; two = 0; odd = []
    for i in idx:
        k = (ia[i], ib[i + o])
        if k not in memo: memo[k] = int((f(k[0]) != g(k[1])).sum())
        if memo[k]:
            rest.append((i, memo[k])); dots += memo[k]; x = f(k[0]); near = [g(ib[min(max(i + o + z, 0), len(ib) - 1)]) for z in (-1, 0, 1)]
            rows = np.stack([(x == y).all(1) for y in near]).any(0); two += rows.all(); odd += [(i, int((~rows).sum()), int(np.argmin(rows)))] if not rows.all() else []
        else: eq += 1
    rgb = max((int(np.abs((ra[k] >> s & 255).astype(int) - (f(k) >> s & 255).astype(int)).max()) for k in range(0, len(ra), max(1, len(ra) // 60)) for s in (0, 8, 16)), default=0)
    print(f'pictures: {len(idx)} frames, offset {o}, distinct {len(ra)}/{len(rb)}, equal {eq}, not {len(rest)} with {dots} dots {rest[:6]}; own colour levels at most {rgb} of 255 from those of MAME')
    print(f'  of the {len(rest)}: {two} are made only of whole lines from MAME pictures one frame before, the same or one after; not: {len(odd)} {odd[:12]}')
    if O and O[0].endswith('.png'):
        from PIL import Image
        pick = [idx[len(idx) * k // 7] for k in range(1, 7)] + [i for i, _ in rest[:2]]
        v = lambda p: np.rot90(np.stack([p >> 16 & 255, p >> 8 & 255, p & 255], -1).astype(np.uint8), 1)
        Image.fromarray(np.vstack([np.hstack([v(ra[ia[i]]) for i in pick]), np.hstack([v(rb[ib[i + o]]) for i in pick])])).save(O[0])
if os.path.exists(B + '.wav') and 'nosound' not in O:
    w = wave.open(B + '.wav'); y = np.frombuffer(w.readframes(w.getnframes()), '<i2').reshape(-1, w.getnchannels())[:, 0].astype(float)
    if os.path.exists(B + '0.wav'):       # the same run without the SN76496: what is left is the Donkey Kong part, which the program never starts
        w = wave.open(B + '0.wav'); y0 = np.frombuffer(w.readframes(w.getnframes()), '<i2').reshape(-1, w.getnchannels())[:, 0].astype(float); c = min(len(y), len(y0)); y = y[:c] - y0[:c]
    x = np.fromfile(A + '.s16', '<i2').astype(float); c = min(len(x), len(y), 48000 * 90); AC = lambda v: v - np.convolve(np.pad(v, (480, 480), 'edge'), np.ones(961) / 961, 'valid')
    x, y = AC(x[:c]), AC(y[:c])
    if y.std() < 1 or x.std() < 1: print(f'sound: silent, tb {x.std():.1f} mame {y.std():.1f}')
    else:
        N = 1 << (2 * c - 1).bit_length(); r = np.fft.irfft(np.fft.rfft(y, N) * np.conj(np.fft.rfft(x, N)), N); r = np.concatenate([r[-4800:], r[:4800]]); o = int(np.argmax(r)) - 4800
        u, v = (x[:c - o], y[o:]) if o >= 0 else (x[-o:], y[:c + o])
        def sp(q): q = np.pad(q, (0, -len(q) % 4096)).reshape(-1, 4096) * np.hanning(4096); return np.abs(np.fft.rfft(q))[:, 2:1700]
        cr = lambda a, b: (a * b).sum() / np.sqrt((a * a).sum() * (b * b).sum())
        print(f'sound: offset {o} samples, waveform {cr(u, v):.4f}, spectrum {cr(sp(u), sp(v)):.4f}, level mame/tb {v.std() / u.std():.3f}')
