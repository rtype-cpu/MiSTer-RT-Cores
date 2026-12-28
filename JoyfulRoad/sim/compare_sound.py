#!/usr/bin/env python3
"""compare_sound.py <mame.wav> <core.s16>: loudness per second and per frequency band. MAME's sound
goes through the core's high-pass (9.1 Hz) first: it has no coupling capacitor, so each change of
the level would count as sound.
compare_sound.py <mame.wav> <core.ay12> 1|2: one chip, against a MAME with the other one silent."""
import sys, wave
import numpy as np
r = 48000; w = wave.open(sys.argv[1]); a = np.frombuffer(w.readframes(w.getnframes()), np.int16).reshape(-1, w.getnchannels())[:, 0].astype(float)
b = np.fromfile(sys.argv[2], np.int16).astype(float); one = len(sys.argv) > 3
if one: b = b[int(sys.argv[3]) - 1::2] * 2                  # .ay12 has half the size of the output
def high(x):
    n = 1 << int(np.ceil(np.log2(len(x) + r))); f = np.fft.rfftfreq(n, 1 / r); return np.fft.irfft(np.fft.rfft(x, n) * (1j * f / (1j * f + 9.1)), n)[:len(x)]
a = high(a); b = high(b) if one else b
n = min(len(a), len(b)) // r; a, b = a[:n * r].reshape(n, r), b[:n * r].reshape(n, r)
ra, rb = (np.sqrt((x ** 2).mean(1)) for x in (a, b)); loud = ra > 60
if not loud.any(): sys.exit('%d seconds, silent; loudest core %.0f' % (n, rb.max()))
q = rb[loud] / ra[loud]
print('%d seconds, %d with sound; core / MAME loudness: %.3f (%+.2f dB; per second %.3f to %.3f); core in the silent seconds at most %.0f' % (n, loud.sum(), np.sqrt((rb[loud] ** 2).sum() / (ra[loud] ** 2).sum()), 10 * np.log10((rb[loud] ** 2).sum() / (ra[loud] ** 2).sum()), q.min(), q.max(), rb[~loud].max() if (~loud).any() else 0))
f = np.fft.rfftfreq(r, 1 / r); A, B = ((np.abs(np.fft.rfft(x[loud] * np.hanning(r))) ** 2).sum(0) for x in (a, b))
for lo, hi in ((30, 100), (100, 300), (300, 1000), (1000, 3000), (3000, 8000), (8000, 20000)):
    m = (f >= lo) & (f < hi); print('%6d-%-6d Hz  %.3f, %4.1f %% of the sound' % (lo, hi, np.sqrt(B[m].sum() / max(A[m].sum(), 1e-9)), 100 * A[m].sum() / A.sum()))
print('highest value: core %.0f, MAME %.0f' % (abs(b).max(), abs(a).max()))
