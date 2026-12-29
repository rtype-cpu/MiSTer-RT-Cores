#!/usr/bin/env python3
"""compare_sound.py <mame.wav> <simulation.s16>     both 48 kHz

Loudness and likeness of the two recordings, in pieces of half a second that have sound."""
import sys, wave
import numpy as np
w = wave.open(sys.argv[1]); a = np.frombuffer(w.readframes(w.getnframes()), np.int16).reshape(-1, w.getnchannels())[:, 0].astype(float); assert w.getframerate() == 48000
b = np.fromfile(sys.argv[2], np.int16).astype(float); n = min(len(a), len(b)); r, g = [], []
def hp(x):                                          # without the slow part, which depends on the coupling
    c = np.concatenate([[0], np.cumsum(x)]); k = 480; m = (c[2 * k:] - c[:-2 * k]) / (2 * k); return x[k:k + len(m)] - m
for s in range(0, n - 26000, 24000):
    x = hp(a[s + 960:s + 24960]); X = np.sqrt((x ** 2).mean())
    if X < 30: continue
    y = hp(b[s:s + 25920]); f = 1 << 16
    c = np.fft.irfft(np.fft.rfft(y, f) * np.conj(np.fft.rfft(x, f)), f)[:len(y) - len(x)]; k = int(c.argmax()); z = y[k:k + len(x)]
    r.append(float((x * z).sum() / np.sqrt((x ** 2).sum() * (z ** 2).sum() + 1e-9))); g.append(float(np.sqrt((z ** 2).mean()) / X))
print(f'{len(r)} pieces with sound, likeness median {np.median(r):.3f} lowest {min(r):.3f}, core / MAME loudness {np.median(g):.3f} ({min(g):.3f} to {max(g):.3f}); peak MAME {abs(a).max():.0f} core {abs(b).max():.0f}' if r else 'no sound')
