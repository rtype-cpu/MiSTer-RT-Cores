#!/usr/bin/env python3
"""pauses.py file.s16|file.wav [seconds]: quiet stretches in the sound (10 ms steps that move less than 1/250 of full scale)"""
import sys, wave
import numpy as np
f = sys.argv[1]; least = float(sys.argv[2]) if len(sys.argv) > 2 else 1.0
if f.endswith('.wav'):
    w = wave.open(f); x = np.frombuffer(w.readframes(w.getnframes()), '<i2').reshape(-1, w.getnchannels())[:, 0]; r = w.getframerate()
else: x = np.fromfile(f, '<i2'); r = 48000
n = r // 100; y = x[:len(x) // n * n].reshape(-1, n).astype(int); q = (y.max(1) - y.min(1)) < 262
out = []; i = 0
while i < len(q):
    j = i
    while j < len(q) and q[j] == q[i]: j += 1
    if q[i] and (j - i) / 100 >= least: out.append((i / 100, (j - i) / 100))
    i = j
print(f, f'{len(x) / r:.1f} s, quiet {q.mean() * 100:.1f} %, pauses of {least} s and more: {len(out)}, longest {max((d for _, d in out), default=0):.2f} s')
for a, d in sorted(out, key=lambda t: -t[1])[:12]: print(f'  at {a:8.2f} s: {d:.2f} s')
