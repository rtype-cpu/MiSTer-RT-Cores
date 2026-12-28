#!/usr/bin/env python3
"""loud.py <tb prefix> <mame prefix> <from s> <to s> : the sound of the core against the one of MAME over time.
One gain for the whole run is taken out first (MAME plays at a quarter of the level)."""
import sys, wave
import numpy as np
A, B = sys.argv[1:3]; a, b = map(float, sys.argv[3:5]); R = 48000
w = wave.open(B + '.wav'); y = np.frombuffer(w.readframes(w.getnframes()), '<i2').reshape(-1, w.getnchannels())[:, 0].astype(float); x = np.fromfile(A + '.s16', '<i2').astype(float)
ac = lambda v: v - np.convolve(np.pad(v, (480, 480), 'edge'), np.ones(961) / 961, 'valid')
s = slice(int(a * R), min(len(x), len(y), int(b * R))); x, y = ac(x)[s], ac(y)[s]; g = y.std() / x.std()
fr = lambda v, n: v[:len(v) // n * n].reshape(-1, n); rms = lambda v, n: np.sqrt((fr(v, n) ** 2).mean(1)); sp = lambda v: np.abs(np.fft.rfft(fr(v, 4096) * np.hanning(4096)))[:, 2:1700]
print(f'{len(x) / R:.1f} s of play, gain mame/core {g:.4f}')
for n, t in ((R, '1 s'), (R // 20, '50 ms')):
    p, q = rms(x, n) * g, rms(y, n); on = np.maximum(p, q) > 0.05 * q.max(); d = 20 * np.log10(np.maximum(p[on], .1) / np.maximum(q[on], .1))
    print(f'loudness in steps of {t}: {on.sum()} of {len(on)} with sound, likeness {np.corrcoef(p, q)[0, 1]:.4f}, difference mean {d.mean():+.2f} dB, 95 % within {np.percentile(np.abs(d), 95):.2f} dB, largest {np.abs(d).max():.2f} dB; only one of the two silent: {int(((p > 0.05 * q.max()) != (q > 0.05 * q.max())).sum())}')
    if t == '1 s': print('  each second, dB: ' + ' '.join(f'{v:+.1f}' for v in d))
X, Y = sp(x), sp(y); c = (X * Y).sum(1) / np.sqrt((X * X).sum(1) * (Y * Y).sum(1) + 1e-9); l = Y.sum(1) > .05 * Y.sum(1).max()
print(f'likeness of the spectrum: whole {(X * Y).sum() / np.sqrt((X * X).sum() * (Y * Y).sum()):.4f}, blocks of 85 ms: median {np.median(c[l]):.4f}, lowest tenth {np.percentile(c[l], 10):.4f}')
F = np.fft.rfftfreq(4096, 1 / R)[2:1700]; P, Q = (X ** 2).sum(0) * g * g, (Y ** 2).sum(0)
print('bands: ' + ', '.join(f'{lo}-{hi} Hz {10 * np.log10(P[(F >= lo) & (F < hi)].sum() / Q[(F >= lo) & (F < hi)].sum()):+.2f} dB ({Q[(F >= lo) & (F < hi)].sum() / Q.sum() * 100:.1f} %)' for lo, hi in ((20, 200), (200, 500), (500, 1000), (1000, 2000), (2000, 5000), (5000, 10000), (10000, 19900))))
