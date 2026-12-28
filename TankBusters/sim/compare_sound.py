#!/usr/bin/env python3
"""compare_sound.py <mame.wav> <simulation .s16>: loudness in pitch bands of both, every 0.25 s."""
import sys, wave
import numpy as np
w = wave.open(sys.argv[1]); a = np.frombuffer(w.readframes(w.getnframes()), np.int16).reshape(-1, w.getnchannels())[:, 0].astype(np.float32); ra = w.getframerate()
b = np.fromfile(sys.argv[2], np.int16).astype(np.float32); rb = 57.272727e6 / 1024
def bands(x, r):
    n = int(r / 4); m = len(x) // n; s = np.abs(np.fft.rfft(x[:m * n].reshape(m, n) * np.hanning(n), axis=1)) ** 2 / n ** 2; f = np.fft.rfftfreq(n, 1 / r)
    return np.stack([np.sqrt(s[:, (f >= lo) & (f < hi)].sum(1)) for lo, hi in ((60, 300), (300, 1000), (1000, 3000), (3000, 10000))])
A, B = bands(a, ra), bands(b, rb); m = min(A.shape[1], B.shape[1]); A, B = A[:, :m], B[:, :m]
g = np.sqrt((B ** 2).sum() / (A ** 2).sum()); print(f'{m / 4:.0f} s, core is {g:.2f} times as loud')
for i, n in enumerate(('60-300 Hz', '300-1000 Hz', '1-3 kHz', '3-10 kHz')):
    print(f'  {n}: {100 * np.sqrt((B[i] ** 2).sum() / (A[i] ** 2).sum()) / g:.0f}% of MAME after that, correlation {np.corrcoef(A[i], B[i])[0, 1]:.3f}')
