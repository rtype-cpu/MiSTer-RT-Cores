#!/usr/bin/env python3
"""compare_sound.py <mame.wav> <simulation .s16>: level and likeness of the sound, second by second. Simulation without effects (fx=0)."""
import sys, wave
import numpy as np
w = wave.open(sys.argv[1]); a = np.frombuffer(w.readframes(w.getnframes()), np.int16).reshape(-1, w.getnchannels())[:, 0].astype(float)
b = np.fromfile(sys.argv[2], np.int16).astype(float); n = min(len(a), len(b)); a, b = a[:n], b[:n]
def hp(x):                      # the same coupling capacitor for both
    y = np.zeros_like(x); l = 0.
    for i, v in enumerate(x): y[i] = v - l; l += y[i] / 1024
    return y
a = hp(a); S = 48000; r = []
for i in range(0, n - S, S):
    x, y = a[i:i + S], b[i:i + S]
    if x.std() < 30 and y.std() < 60: continue
    best = (0, 0)
    for d in range(-100, 101):
        u, v = (x[d:], y[:S - d]) if d >= 0 else (x[:d], y[-d:])
        c = np.corrcoef(u, v)[0, 1]
        if c > best[0]: best = (c, d)
    r.append((i // S, best[0], best[1], y.std() / max(x.std(), 1)))
for t in r: print('second %d: likeness %.3f, shift %d samples, level x%.2f' % t)
if r: print('worst likeness %.3f, middle %.3f, over %d seconds with sound' % (min(t[1] for t in r), np.median([t[1] for t in r]), len(r)))
