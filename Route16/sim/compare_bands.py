#!/usr/bin/env python3
"""compare_bands.py <mame.wav> <simulation .s16>: loudness in eight bands, second by second, in dB, core minus MAME."""
import sys, wave
import numpy as np
w = wave.open(sys.argv[1]); a = np.frombuffer(w.readframes(w.getnframes()), np.int16).reshape(-1, w.getnchannels())[:, 0].astype(float)
b = np.fromfile(sys.argv[2], np.int16).astype(float); S = 48000
E = [60, 125, 250, 500, 1000, 2000, 4000, 8000, 16000]
print('second  ' + ''.join('%7d' % e for e in E[:-1]) + '   MAME peak, core peak')
for i in range(0, min(len(a), len(b)) - S, S):
    x, y = a[i:i + S], b[i:i + S]
    if x.std() < 30 and y.std() < 60: continue
    f = [abs(np.fft.rfft((u - u.mean()) * np.hanning(S))) ** 2 for u in (x, y)]
    print('%6d  ' % (i // S) + ''.join('%7.1f' % (10 * np.log10((f[1][l:h].sum() + 1e6) / (f[0][l:h].sum() + 1e6))) for l, h in zip(E, E[1:])), '  %d %d' % (abs(x).max(), abs(y).max()))
