#!/usr/bin/env python3
"""compare_sound.py <mame.wav> <simulation .s16> ...: loudness and spectrum of 100 ms blocks. The blocks are sorted by
MAME's loudness, so that soft and loud sounds can be seen apart."""
import sys, wave
import numpy as np
def dc(x):                                  # both without the slow part below 30 Hz
    X = np.fft.rfft(x); X[:int(30 * len(x) / 48000)] = 0; return np.fft.irfft(X, len(x))
w = wave.open(sys.argv[1]); m = np.frombuffer(w.readframes(w.getnframes()), np.int16).reshape(-1, w.getnchannels())[:, 0].astype(float)
B = 4800
for f in sys.argv[2:]:
    s = np.fromfile(f, np.int16).astype(float); n = min(len(s), len(m)) // B * B
    a, b = (dc(x[:n]).reshape(-1, B) for x in (s, m))
    ea, eb = (np.sqrt((x ** 2).mean(1)) for x in (a, b)); on = (eb > 15) | (ea > 15)
    r = 20 * np.log10((ea[on] + 1) / (eb[on] + 1)); e = eb[on]; ref = np.median(r[e >= np.percentile(e, 80)])
    q = np.quantile(e, np.linspace(0, 1, 7))
    A, C = (abs(np.fft.rfft(x[on] * np.hanning(B)))[:, 3:1000] for x in (a, b)); A, C = (x.reshape(len(x), -1, 1).squeeze() for x in (A, C))
    A, C = (np.add.reduceat(x ** 2, np.arange(0, 997, 10), axis=1) ** .5 for x in (A, C))
    c = (A * C).sum(1) / np.sqrt((A ** 2).sum(1) * (C ** 2).sum(1) + 1e-9)
    print(f'{f}: {on.sum()} blocks with sound, loudness correlates {np.corrcoef(ea, eb)[0, 1]:.4f}, spectrum median {np.median(c):.3f}, lowest 5% {np.quantile(c, .05):.3f}, peak {abs(s).max():.0f}')
    print('   soft to loud (MAME level: difference in dB, against the loudest):', '  '.join(f'{q[i]:.0f}-{q[i+1]:.0f}: {np.median(r[(e >= q[i]) & (e <= q[i+1])]) - ref:+.1f}' for i in range(6)))
