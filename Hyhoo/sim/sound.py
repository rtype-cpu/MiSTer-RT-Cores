#!/usr/bin/env python3
"""sound.py run_folder first last: loudness of the core against MAME, in blocks of 85 ms (4096 samples of 48 kHz)."""
import sys, wave
import numpy as np
d, a, b = sys.argv[1], float(sys.argv[2]), float(sys.argv[3])
w = wave.open(d + '/m.wav'); m = np.frombuffer(w.readframes(1 << 30), '<i2').reshape(-1, w.getnchannels())[:, 0].astype(float)
t = np.fromfile(d + '/t.s16', '<i2').astype(float)
n = min(len(m), len(t)); N = 4096; k0, k1 = int(a * 48000) // N, min(int(b * 48000), n - N) // N
win = np.hanning(N); r = []
for k in range(k0, k1):
    M, T = (np.abs(np.fft.rfft(x[k * N:k * N + N] * win))[4:] for x in (m, t))
    if M.sum() < 1e4: continue
    r.append((np.sqrt((M ** 2).mean()), np.sqrt((T ** 2).mean()), (M @ T) / np.sqrt((M @ M) * (T @ T) + 1e-9)))
r = np.array(r); q = r[:, 1] / r[:, 0]; g = np.median(q)
print(f'{len(r)} blocks, core/MAME level: median {g:.3f}, spectrum match: median {np.median(r[:, 2]):.3f}, lowest {r[:, 2].min():.3f}')
o = np.argsort(r[:, 0])
for name, s in zip(('soft', 'middle', 'loud'), np.array_split(o, 3)): print(f'  {name}: {np.median(q[s]):.3f} (10 to 90 %: {np.percentile(q[s], 10):.3f} to {np.percentile(q[s], 90):.3f})')
