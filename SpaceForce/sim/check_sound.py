#!/usr/bin/env python3
"""check_sound.py <mame.wav> <simulation .s16>
Both 48 kHz. Loudness in pieces of 20 ms, and the likeness of the waves in pieces of 0.1 s
(1 is the same wave; each piece may be moved by up to 2 ms)."""
import sys, wave
import numpy as np
w = wave.open(sys.argv[1]); a = np.frombuffer(w.readframes(w.getnframes()), np.int16).reshape(-1, w.getnchannels())[:, 0].astype(float)
b = np.fromfile(sys.argv[2], np.int16).astype(float); n = min(len(a), len(b)); a, b = a[:n], b[:n]
def high(x):                                         # both without the slow part
    c = np.cumsum(np.concatenate([[0], x])); k = 2400; m = (c[k:] - c[:-k]) / k
    return x[k // 2:k // 2 + len(m)] - m
a, b = high(a), high(b); n = len(a)
e = lambda x: np.sqrt((x[:n // 960 * 960].reshape(-1, 960) ** 2).mean(1)); ea, eb = e(a), e(b)
print(f'{w.getframerate()} Hz, {n / 48000:.1f} s, loudest MAME {abs(a).max():.0f}, core {abs(b).max():.0f}')
if ea.max() == 0 or eb.max() == 0: print('one of them is silent'); sys.exit()
print(f'loudness, likeness {np.corrcoef(ea, eb)[0, 1]:.4f}, core / MAME {eb.sum() / ea.sum():.3f}')
r = []
for i in range(200, n - 5000, 4800):
    x = b[i:i + 4800]
    if x.std() < 20: continue
    r.append(max(np.corrcoef(a[i + d:i + d + 4800], x)[0, 1] if a[i + d:i + d + 4800].std() > 0 else 0 for d in range(-96, 97)))
if r: print(f'waves: {len(r)} pieces with sound, likeness median {np.median(r):.3f}, lowest tenth {np.percentile(r, 10):.3f}')
