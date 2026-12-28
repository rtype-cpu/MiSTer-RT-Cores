#!/usr/bin/env python3
"""sound.py MAME_PREFIX CORE_PREFIX: times of the sound writes, and the two recordings"""
import sys, wave
import numpy as np
m, c = sys.argv[1:3]
R = lambda p: [l.split() for l in open(p + '.wr') if ' s ' in l]
a, b = R(m), R(c); n = min(len(a), len(b)); d = np.array([float(y[4]) - float(x[4]) for x, y in zip(a[:n], b[:n])]); d -= d[0]
print(f'{n} sound writes, times drift by {d.min()*1e6:.0f} to {d.max()*1e6:.0f} us')
w = wave.open(m + '.wav'); r = w.getframerate(); x = np.frombuffer(w.readframes(w.getnframes()), '<i2').reshape(-1, w.getnchannels())[:, 0].astype(float)
y = np.fromfile(c + '.s16', '<i2').astype(float); ry = 42380000 / 960
t = np.arange(0, len(y) / ry, 1 / r); y = np.interp(t, np.arange(len(y)) / ry, y)
hp = lambda s: s - np.convolve(s, np.ones(961) / 961, 'same')
x, y = hp(x), hp(y); n = min(len(x), len(y)); x, y = x[:n], y[:n]
off = float(b[0][4]) - float(a[0][4]); k = int(round(off * r)); best = None
for j in range(k - 60, k + 60):
    u, v = (x[:n - j], y[j:]) if j >= 0 else (x[-j:], y[:n + j]); q = min(len(u), len(v)); s = (u[:q] * v[:q]).sum()
    if best is None or s > best[0]: best = (s, j, u[:q], v[:q])
_, j, u, v = best; g = (u * v).sum() / (v * v).sum()
print(f'delay {j/r*1000:.2f} ms, correlation {np.corrcoef(u, v)[0,1]:.4f}, MAME / core level {g:.3f}, core peak {np.abs(v).max():.0f}, MAME peak {np.abs(u).max():.0f}')
W = r // 10
for i in range(0, len(u) - W, W):
    p, q = np.sqrt((u[i:i+W]**2).mean()), np.sqrt((v[i:i+W]**2).mean())
    if p > 20 or q > 20: print(f'{i/r:.1f}s {p:.0f} {q:.0f} ratio {p/max(q,1):.2f} corr {np.corrcoef(u[i:i+W], v[i:i+W])[0,1]:.3f}')
