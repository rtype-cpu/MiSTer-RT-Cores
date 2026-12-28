#!/usr/bin/env python3
"""loudness.py <mame.wav> <core .s16>: sound level in pitch bands, and how well the two follow each other."""
import sys, wave, numpy as np
w = wave.open(sys.argv[1]); a = np.frombuffer(w.readframes(w.getnframes()), np.int16).reshape(-1, w.getnchannels())[:, 0].astype(float)
raw = open(sys.argv[2], 'rb').read(); b = np.frombuffer(raw[:len(raw) & ~1], np.int16).astype(float)
n = min(len(a), len(b)); a, b = a[:n], b[:n]; N = 4096
print(f'{n / 48000:.1f} s, largest value MAME {np.abs(a).max():.0f}, core {np.abs(b).max():.0f}')
A, B = (np.abs(np.fft.rfft(x[:n // N * N].reshape(-1, N) * np.hanning(N), axis=1)) ** 2 for x in (a, b)); f = np.fft.rfftfreq(N, 1 / 48000)
for lo, hi in ((100, 400), (400, 1500), (1500, 5000), (5000, 15000)):
    s = (f >= lo) & (f < hi); p, q = A[:, s].sum(1) ** .5, B[:, s].sum(1) ** .5; on = p > p.max() / 100
    if on.sum() < 3: continue
    r = 20 * np.log10(q[on] / p[on] + 1e-9)
    print(f'  {lo}-{hi} Hz: core {np.median(r):+.2f} dB against MAME (middle half {np.percentile(r, 25):+.2f} to {np.percentile(r, 75):+.2f}), follows it {np.corrcoef(p[on], q[on])[0, 1]:.4f}')
