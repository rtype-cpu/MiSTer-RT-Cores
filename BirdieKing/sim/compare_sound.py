#!/usr/bin/env python3
"""Compares the sound of a tb run (audio=1, 48 kHz) with a MAME recording, 0.1 s at a time.

    compare_sound.py <run.s16> <mame.wav>

Pitch: the strongest frequency above 100 Hz of each piece. Volume: the level of the piece, after one common
factor. Pieces that are silent in both are left out."""
import sys, wave
import numpy as np
a = np.fromfile(sys.argv[1], '<i2').astype(float)
w = wave.open(sys.argv[2]); assert w.getframerate() == 48000
b = np.frombuffer(w.readframes(w.getnframes()), '<i2').astype(float)[::w.getnchannels()]
N = 4800; n = min(len(a), len(b)) // N
win = np.hanning(N); f = np.fft.rfftfreq(N * 4, 1 / 48000); band = (f > 100) & (f < 12000)
def spec(x): return np.abs(np.fft.rfft((x - x.mean()) * win, N * 4)) * band
A, B = [np.array([spec(x[i * N:(i + 1) * N]) for i in range(n)]) for x in (a, b)]
la, lb = np.sqrt((A ** 2).sum(1)) / N, np.sqrt((B ** 2).sum(1)) / N
on = (la > la.max() / 100) & (lb > lb.max() / 100)
only = ((la > la.max() / 100) != (lb > lb.max() / 100)).sum()
pa, pb = f[A.argmax(1)], f[B.argmax(1)]
same = np.abs(pa / np.maximum(pb, 1) - 1) < 0.02
# the peak of one can be the second strongest of the other when two notes sound together
near = np.array([on[i] and A[i][np.abs(f / max(pb[i], 1) - 1) < 0.02].max() > 0.3 * A[i].max() for i in range(n)])
db = 20 * np.log10(la[on] / lb[on]); db -= np.median(db)
print('%s: %.1f s, %d pieces with sound (%d in only one), same strongest tone %d, MAME\'s tone clearly present %d; volume differs by %.1f dB (middle half), %.1f dB (90%%); peak %d'
      % (sys.argv[1], n / 10, on.sum(), only, (same & on).sum(), ((same | near) & on).sum(), np.percentile(np.abs(db), 50), np.percentile(np.abs(db), 90), np.abs(a).max()))
