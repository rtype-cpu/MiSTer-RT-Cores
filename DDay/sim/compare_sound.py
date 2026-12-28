#!/usr/bin/env python3
"""compare_sound.py <mame.wav> <core.s16>: loudness per second and per frequency band."""
import sys, wave
import numpy as np
w = wave.open(sys.argv[1]); a = np.frombuffer(w.readframes(w.getnframes()), np.int16).reshape(-1, w.getnchannels())[:, 0].astype(float)
b = np.fromfile(sys.argv[2], np.int16).astype(float)
n = min(len(a), len(b)) // 48000; r = 48000
a, b = a[:n * r].reshape(n, r), b[:n * r].reshape(n, r)
a, b = (x - x.mean(1, keepdims=True) for x in (a, b))
ra, rb = (np.sqrt((x ** 2).mean(1)) for x in (a, b))
loud = ra > 20
print('%d seconds, %d with sound; core / MAME loudness: %.3f (per second %.3f to %.3f)' % (n, loud.sum(), rb[loud].mean() / ra[loud].mean(), (rb[loud] / ra[loud]).min(), (rb[loud] / ra[loud]).max()) if loud.any() else '%d seconds, silent' % n)
f = np.fft.rfftfreq(r, 1 / r); A, B = ((np.abs(np.fft.rfft(x[loud] * np.hanning(r))) ** 2).sum(0) for x in (a, b))
for lo, hi in ((30, 100), (100, 300), (300, 1000), (1000, 3000), (3000, 8000), (8000, 20000)):
    m = (f >= lo) & (f < hi); print('%6d-%-6d Hz  %.3f' % (lo, hi, np.sqrt(B[m].sum() / max(A[m].sum(), 1e-9))))
