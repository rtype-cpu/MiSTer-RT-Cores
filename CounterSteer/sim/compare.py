#!/usr/bin/env python3
"""compare.py <out folder> [nosound] : one run of the core (t) against MAME (m), pictures: v (drawn by the core from MAME's memory) against m"""
import sys, os, wave
import numpy as np
D = sys.argv[1]; A, B, V = (f'{D}/{x}' for x in 'tmv'); RAM = 0x2a00
R = {'shared': (0, 0x1000), 'sprites': (0x1000, 0x1200), 'text': (0x1200, 0x1a00), 'map': (0x1a00, 0x2a00)}
if os.path.exists(A + '.ram') and os.path.getsize(A + '.ram'):
    ma, mb = (np.memmap(p + '.ram', np.uint8, 'r').reshape(-1, RAM) for p in (A, B)); n = min(len(ma), len(mb))
    # the stacks: they hold the places where the waiting loops were interrupted
    mask = np.ones(RAM, bool); mask[0x2e0:0x32a] = False; mask[0xe80:0xeb8] = False; mask[0xda0:0xe00] = False; mask[0xfa0:0x1000] = False; mask[0x100:0x12a] = False
    diff = np.zeros((n, 4), int); where = {k: np.zeros(RAM, int) for k in R}
    for i in range(n):
        d = (ma[i] != mb[i]) & mask
        if d.any():
            for j, (k, (a, b)) in enumerate(R.items()):
                diff[i, j] = d[a:b].sum()
                if diff[i, j]: where[k][a:b] += d[a:b]
    print(f'memory: {n} frames: ' + ', '.join(f'{k} {(diff[:, j] == 0).sum()} equal' for j, k in enumerate(R)))
    for j, k in enumerate(R):
        q = np.nonzero(diff[:, j])[0]
        if len(q):
            w = where[k]; top = np.argsort(-w)[:14]; f = lambda x: x if x < 0x1200 else x + 0xe00 if x < 0x1a00 else x - 0xa00
            print(f'  {k}: frames {q[:8].tolist()}..{q[-1]}; ' + ' '.join(f'{f(x):04x}:{w[x]}' for x in top if w[x]))
def writes(p, kind):
    f = 0; q = []
    for l in open(p + '.log'):
        t = l.split()
        if len(t) < 4: continue
        if t[1] == 'frame': f = int(t[0])
        elif t[1] == kind: q.append((int(t[0]) - f, t[2] + ('' if t[2] in ('3000', '3001', '3005', '3006') and (kind == 'main' or t[2] > '3004') else t[3])))   # these work by the address alone
    return q
for k in ('main', 'sub', 'snd'):
    a, b = writes(A, k), writes(B, k); c = min(len(a), len(b)); s = next((i for i in range(c) if a[i][1] != b[i][1]), c); dt = np.array([a[i][0] - b[i][0] for i in range(s)] or [0])
    print(f'  {k} writes: first {s} of {len(a)}/{len(b)} equal, time in the frame differs by {dt.min()} to {dt.max()} of 33333 (median {np.median(dt):.0f})')
if os.path.exists(V + '.raw') and os.path.getsize(V + '.raw'):
    w, h = map(int, open(B + '.siz').read().split())
    ra, rb = np.memmap(V + '.raw', '<u4', 'r').reshape(-1, 240, 256), np.memmap(B + '.raw', '<u4', 'r').reshape(-1, h, w); ia, ib = (np.loadtxt(p + '.idx', int, ndmin=1) for p in (V, B))
    q = lambda r, k: r[k] & 0xffffff; idx = [i for i in range(len(ia)) if ia[i] >= 0 and i + 1 < len(ib)]
    eq = 0; rest = []; memo = {}; seen = set()
    for i in idx:
        k = (ia[i], ib[i + 1])                                    # MAME hands out the picture one frame later
        if k not in memo: memo[k] = int((q(ra, k[0]) != q(rb, k[1])).sum())
        seen.add(k[1])
        if memo[k]: rest.append((i, memo[k]))
        else: eq += 1
    print(f'pictures: {len(idx)} compared, {len(seen)} different ones, {eq} equal, other {len(rest)} {rest[:8]}')
    from PIL import Image
    pick = [idx[len(idx) * k // 7] for k in range(1, 7)] + [i for i, _ in rest[:1]]
    f = lambda p: np.rot90(np.stack([p >> 16 & 255, p >> 8 & 255, p & 255], -1).astype(np.uint8), 1)
    Image.fromarray(np.vstack([np.hstack([f(ra[ia[i]]) for i in pick]), np.hstack([f(rb[ib[i + 1]]) for i in pick])])).save(D + '/pic.png')
if os.path.exists(B + '.wav') and 'nosound' not in sys.argv:
    w = wave.open(B + '.wav'); y = np.frombuffer(w.readframes(w.getnframes()), '<i2').reshape(-1, w.getnchannels())[:, 0].astype(float)
    x = np.fromfile(A + '.s16', '<i2'); x = x[:len(x) // 3 * 3].reshape(-1, 3).astype(float); c = min(len(x), len(y), 48000 * 90); x = x[:c]; y = y[:c]
    n = c // 4096
    def sp(q): return np.abs(np.fft.rfft(q[:n * 4096].reshape(n, 4096) * np.hanning(4096)))[:, 2:1700]
    S, Y = sp(x[:, 0]), sp(y); L = np.sqrt((Y ** 2).sum(1)); K = np.sqrt((S ** 2).sum(1)); on = L > L.max() * .02
    if on.any():
        cr = (S * Y).sum(1)[on] / (L[on] * K[on] + 1e-9); rt = L[on] / (K[on] + 1e-9)
        print(f'sound: {on.sum()} of {n} pieces of 85 ms with sound, spectrum alike: median {np.median(cr):.3f}, lowest tenth {np.quantile(cr, .1):.3f}; level mame/core median {np.median(rt):.3f}, 10-90 % {np.quantile(rt, .1):.3f}-{np.quantile(rt, .9):.3f}; core peak {np.abs(x[:, 0]).max():.0f}, mame peak {np.abs(y).max():.0f}')
        P, Q = sp(x[:, 1]), sp(x[:, 2]); bands = [(2, 20), (20, 60), (60, 150), (150, 400), (400, 1000), (1000, 1690)]
        F = lambda Z: np.stack([(Z[on][:, a:b] ** 2).sum(1) for a, b in bands], 1).ravel(); X = np.stack([F(P), F(Q)], 1); Yv = F(Y); W = 1 / (Yv + Yv.mean() * .01)
        g = np.linalg.lstsq(X * W[:, None], Yv * W, rcond=None)[0]; print('  best gains for psg and dac:', np.sqrt(np.maximum(g, 0)).round(2), ' (the core: 32, 64)')
