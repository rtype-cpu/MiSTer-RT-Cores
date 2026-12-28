#!/usr/bin/env python3
"""compare_ay.py <mame.wav of a capture with AYONLY=1> <ay.s16 of tb with ay=1>    loudness of the three AYs alone, MAME against the core

Both at 48 kHz from power-on. Slices of 50 ms, constant part taken out, sorted by loudness."""
import sys, wave
import numpy as np
w = wave.open(sys.argv[1]); a = np.frombuffer(w.readframes(w.getnframes()), '<i2').reshape(-1, w.getnchannels())[:, 0].astype(float)
b = np.fromfile(sys.argv[2], '<i2').astype(float); N = w.getframerate() // 20
n = min(len(a), len(b)) // N
rms = lambda x: np.array([x[i * N:(i + 1) * N].std() for i in range(n)])
A, B = rms(a), rms(b); on = (A > A.max() * .003) & (B > B.max() * .003)
k = np.median(B[on] / A[on]); print(f'{n} slices, {on.sum()} with sound in both, in one only: {((A > A.max() * .01) != (B > B.max() * .01)).sum()}; correlation of the loudness {np.corrcoef(A[on], B[on])[0, 1]:.3f}')
o = np.argsort(A * on)[-on.sum():]
for name, q in zip(('softest', 'soft', 'middle', 'loud', 'loudest'), np.array_split(o, 5)):
    print(f'  {name:8} fifth: core / MAME = {np.median(B[q] / A[q]) / k:.2f} of the median, {np.percentile(B[q] / A[q], 10) / k:.2f} to {np.percentile(B[q] / A[q], 90) / k:.2f}')
F = np.fft.rfftfreq(N, 1 / w.getframerate())
P = lambda x: sum(np.abs(np.fft.rfft((x[i * N:(i + 1) * N] - x[i * N:(i + 1) * N].mean()) * np.hanning(N))) ** 2 for i in np.nonzero(on)[0])
pa, pb = P(a), P(b)
for lo, hi in ((20, 150), (150, 600), (600, 2500), (2500, 10000)):
    m = (F >= lo) & (F < hi); print(f'  {lo:5} to {hi:5} Hz: core / MAME = {np.sqrt(pb[m].sum() / pa[m].sum()) / k:.2f}')
