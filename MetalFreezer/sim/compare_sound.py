#!/usr/bin/env python3
"""compare_sound.py <mame.wav> <simulation .s16>: loudness in four pitch bands, in
steps of 0.1 s, of a run with rate=1 against MAME's recording of the same run."""
import sys, wave
import numpy as np
w = wave.open(sys.argv[1]); fm = w.getframerate()
a = np.frombuffer(w.readframes(w.getnframes()), '<i2').reshape(-1, w.getnchannels()).mean(1)
b = np.fromfile(sys.argv[2], '<i2').astype(float); fs = 48e6 / 1024
def bands(x, f):
    n = 4096; m = int(len(x) / f * 10) - 1; o = []
    for i in range(m):
        s = x[int(i * f / 10):][:n]
        if len(s) < n: break
        p = np.abs(np.fft.rfft((s - s.mean()) * np.hanning(n))) ** 2; q = np.fft.rfftfreq(n, 1 / f)
        o.append([np.sqrt(p[(q >= l) & (q < h)].sum()) for l, h in ((40, 300), (300, 1000), (1000, 3000), (3000, 12000))])
    return np.array(o) / n
A, B = bands(a, fm), bands(b, fs); m = min(len(A), len(B)); A, B = A[:m], B[:m]
print(f'{m / 10:.1f} s, loudest value MAME {int(abs(a).max())}, core {int(abs(b).max())}, silent steps MAME {(A.sum(1) < 1).sum()}, core {(B.sum(1) < 1).sum()}')
for i, n in enumerate(('40-300 Hz', '300-1000 Hz', '1-3 kHz', '3-12 kHz')):
    print(f'  {n}: core / MAME {np.sqrt((B[:, i] ** 2).sum() / max((A[:, i] ** 2).sum(), 1e-9)):.3f}, correlation {np.corrcoef(A[:, i], B[:, i])[0, 1]:.4f}')
