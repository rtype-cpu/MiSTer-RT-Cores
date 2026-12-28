#!/usr/bin/env python3
"""sound_compare.py <core .s16> <mame .wav> [start seconds] [seconds] : loudness per second, 7 tone bands, spectrum"""
import sys, wave
import numpy as np
F = 48000; t0 = int(sys.argv[3]) if len(sys.argv) > 3 else 0; n = int(sys.argv[4]) if len(sys.argv) > 4 else 60
x = np.fromfile(sys.argv[1], '<i2').astype(float); w = wave.open(sys.argv[2]); c = w.getnchannels()
assert w.getframerate() == F
y = np.frombuffer(w.readframes(w.getnframes()), '<i2').reshape(-1, c)[:, 0].astype(float)
x, y = x[t0 * F:(t0 + n) * F], y[t0 * F:(t0 + n) * F]; x -= x.mean(); y -= y.mean()
db = lambda v: 20 * np.log10(max(v, 1e-9))
r = lambda v: np.sqrt((v.reshape(-1, F) ** 2).mean(1))
a, b = r(x), r(y); k = (a > 30) & (b > 30)
d = np.array([db(p) - db(q) for p, q in zip(a[k], b[k])])
print(f'{t0} to {t0 + n} s: {int(k.sum())} seconds with sound in both, only core {int(((a > 30) & (b <= 30)).sum())}, only mame {int(((a <= 30) & (b > 30)).sum())}')
print(f'loudness per second, core - mame: mean {d.mean():+.2f} dB, from {d.min():+.2f} to {d.max():+.2f}, spread {d.std():.2f}; loudness curves correlate {np.corrcoef(a, b)[0, 1]:.4f}')
S = lambda v: np.abs(np.fft.rfft(v.reshape(-1, F // 10) * np.hanning(F // 10), axis=1)); X, Y = S(x), S(y)
f = np.fft.rfftfreq(F // 10, 1 / F)
for lo, hi in ((20, 150), (150, 400), (400, 1000), (1000, 2500), (2500, 5000), (5000, 10000), (10000, 20000)):
    m = (f >= lo) & (f < hi); p, q = np.sqrt((X[:, m] ** 2).sum(1)), np.sqrt((Y[:, m] ** 2).sum(1))
    print(f'  {lo:5d} to {hi:5d} Hz: core - mame {db(np.sqrt((p ** 2).mean())) - db(np.sqrt((q ** 2).mean())):+.2f} dB, over time correlates {np.corrcoef(p, q)[0, 1]:.4f}, share of the sound {100 * (q ** 2).sum() / (Y ** 2).sum():.2f} %')
m = (f >= 20) & (f < 20000); A, B = X[:, m], Y[:, m]
print(f'spectrum over time (0.1 s steps) correlates {(A * B).sum() / np.sqrt((A * A).sum() * (B * B).sum()):.4f}, whole spectrum {np.corrcoef(np.log(A.mean(0) + 1), np.log(B.mean(0) + 1))[0, 1]:.4f} (log)')
