#!/usr/bin/env python3
"""sound.py <tb prefix> <mame prefix> [seconds] : loudness for each second, 7 tone bands, likeness of the spectrum"""
import sys, wave
import numpy as np
A, B = sys.argv[1:3]; S = int(sys.argv[3]) if len(sys.argv) > 3 else 60; F = 48000; N = 4096
w = wave.open(B + '.wav'); y = np.frombuffer(w.readframes(w.getnframes()), '<i2').reshape(-1, w.getnchannels())[:, 0].astype(float); x = np.fromfile(A + '.s16', '<i2').astype(float)
x, y = x[:S * F], y[:S * F]; n = min(len(x), len(y)) // N
sp = lambda v: np.abs(np.fft.rfft(v[:n * N].reshape(n, N) * np.hanning(N)))[:, :]
X, Y = sp(x), sp(y); f = np.fft.rfftfreq(N, 1 / F); X[:, f < 30] = 0; Y[:, f < 30] = 0
def sec(P): e = (P ** 2).sum(1); return np.array([np.sqrt(e[int(k * F / N):int((k + 1) * F / N)].mean()) for k in range(n * N // F)])
u, v = sec(X), sec(Y); top = v.max(); k = (v > top * 0.003) | (u > top * 0.003); d = 20 * np.log10((u + 1) / (v + 1))
print(f'  {len(u)} s, {int(k.sum())} with sound; loudness of each second, core against MAME in dB: median {np.median(d[k]):+.2f}, lowest {d[k].min():+.2f}, highest {d[k].max():+.2f}, within 1 dB {int((abs(d[k]) <= 1).sum())} of {int(k.sum())}')
print('   ', ' '.join(f'{q:+.1f}' if m else '.' for q, m in zip(d, k)))
E = [30, 125, 250, 500, 1000, 2000, 4000, 20000]
for a, b in zip(E, E[1:]):
    m = (f >= a) & (f < b); p, q = np.sqrt((X[:, m] ** 2).sum()), np.sqrt((Y[:, m] ** 2).sum()); print(f'  {a}-{b} Hz: {20 * np.log10(p / q):+.2f} dB, share of MAME\'s energy {100 * q * q / (Y ** 2).sum():.1f} %')
e = np.sqrt((Y ** 2).sum(1)); g = np.sqrt((X ** 2).sum(1)); m = (e > e.max() * .003) | (g > e.max() * .003); c = (X * Y).sum(1)[m] / (e * g + 1e-9)[m]
P, Q = np.sqrt((X ** 2).mean(0)), np.sqrt((Y ** 2).mean(0))
print(f'  likeness of the spectrum: whole {(P * Q).sum() / np.sqrt((P * P).sum() * (Q * Q).sum()):.4f}; {int(m.sum())} blocks of 85 ms: median {np.median(c):.3f}, lowest {c.min():.3f}')
