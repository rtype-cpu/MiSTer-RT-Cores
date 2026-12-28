#!/usr/bin/env python3
"""snd_cmp.py <raw from snd_tb> <mame wav> : level of each source against MAME, by least squares on the spectra of 43 ms pieces"""
import sys, wave, numpy as np
x = np.fromfile(sys.argv[1], '<i2'); x = x[:len(x) // 3 * 3].reshape(-1, 3).astype(float); w = wave.open(sys.argv[2]); y = np.frombuffer(w.readframes(w.getnframes()), '<i2').reshape(-1, w.getnchannels())[:, 0].astype(float)
n = min(len(x), len(y)); x, y = x[4800:n], y[4800:n]; F = 2048
def sp(q): q = q[:len(q) // F * F].reshape(-1, F); return np.abs(np.fft.rfft((q - q.mean(1, keepdims=True)) * np.hanning(F))) [:, 2:900]
Y = sp(y); X = [sp(x[:, k]) for k in range(3)]; on = [q.sum(1) > 0 for q in X]
e = lambda q: (q ** 2).sum(1)
print('seconds with sound: mame %.1f, AY %.1f, MSM %.1f, DAC %.1f' % tuple(((e(q) > 1e6).sum() * F / 48000) for q in [Y] + X))
for k, nm in enumerate(('AY', 'MSM', 'DAC')):
    o = [j for j in range(3) if j != k]; s = (e(X[k]) > 1e8) & (e(X[o[0]]) + e(X[o[1]]) < 1e-3 * e(X[k]))
    if s.sum() < 3: print(nm, 'never alone'); continue
    a, b = X[k][s], Y[s]; r = np.sqrt(e(b) / e(a)); print(f'{nm}: alone in {s.sum()} pieces, level mame/core {np.median(r):.3f} ({np.percentile(r, 10):.3f}-{np.percentile(r, 90):.3f}), spectrum {(a * b).sum() / np.sqrt((a * a).sum() * (b * b).sum()):.4f}')
P = np.stack([(q ** 2).sum(1) for q in X], 1); s = e(Y) > 1e6
g = np.linalg.lstsq(P[s] / e(Y)[s][:, None], np.ones(s.sum()), rcond=None)[0]; print('power fit, level mame/core:', np.sqrt(np.maximum(g, 0)).round(3))
