#!/usr/bin/env python3
"""compare_sound.py <mame.wav> <simulation .s16> [last second]
Loudness of the core against MAME in pieces of 50 ms, without the constant part.
Both are 48 kHz. Says how much louder the core is, how far the ratio wanders
between pieces, and how alike the two waves are (1 = same shape)."""
import sys, wave
import numpy as np
w = wave.open(sys.argv[1]); ch = w.getnchannels(); assert w.getframerate() == 48000
a = np.frombuffer(w.readframes(w.getnframes()), '<i2').reshape(-1, ch).astype(float)
b = np.fromfile(sys.argv[2], '<i2').astype(float)
n = min(len(a), len(b)); n = min(n, int(float(sys.argv[3]) * 48000)) if len(sys.argv) > 3 else n
print(f'  MAME channels {ch}, all alike: {bool((a == a[:, :1]).all())}; compared {n / 48000:.2f} s')
a = a[:n, 0]; b = b[:n]
P = 2400; m = n // P
A = a[:m * P].reshape(m, P); B = b[:m * P].reshape(m, P)
A = A - A.mean(1, keepdims=True); B = B - B.mean(1, keepdims=True)
ra = np.sqrt((A ** 2).mean(1)); rb = np.sqrt((B ** 2).mean(1)); on = ra > 50
print(f'  pieces with sound: MAME {int(on.sum())}, core {int((rb > 50).sum())}, both {int((on & (rb > 50)).sum())} of {m}')
if on.any():
    q = 20 * np.log10(rb[on] / ra[on] + 1e-9)
    print(f'  core louder by {np.median(q):.2f} dB (middle value); 5 % to 95 %: {np.percentile(q, 5):.2f} to {np.percentile(q, 95):.2f} dB')
    c = []; at = []
    for x, y in zip(A[on], B[on]):                      # best match within +-25 ms
        f = np.fft.irfft(np.fft.rfft(y, 2 * P) * np.conj(np.fft.rfft(x, 2 * P)))
        s = np.r_[f[:1200], f[-1200:]]; k = s.max(); j = int(s.argmax()); at.append(j if j < 1200 else j - 2400); c.append(k / np.sqrt((x ** 2).sum() * (y ** 2).sum() + 1e-9))
    print(f'  likeness of the waves: middle value {np.median(c):.3f}, lowest 5 % {np.percentile(c, 5):.3f}')
    print(f'  core later than MAME by {np.median(at) / 48:.2f} ms (middle value); 25 % to 75 %: {np.percentile(at, 25) / 48:.2f} to {np.percentile(at, 75) / 48:.2f} ms')
print(f'  loudest sample: MAME {int(np.abs(a).max())}, core {int(np.abs(b).max())} of 32767')
