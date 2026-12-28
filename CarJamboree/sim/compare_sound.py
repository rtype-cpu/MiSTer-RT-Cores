#!/usr/bin/env python3
"""compare_sound.py <capture folder> <simulation prefix>: loudness and spectrum of the
simulation's sound against MAME's, in pieces of 1/4 second, shifted for the best match."""
import sys, wave, numpy as np
w = wave.open(sys.argv[1] + '/mame.wav'); a = np.frombuffer(w.readframes(w.getnframes()), np.int16).reshape(-1, w.getnchannels())[:, 0].astype(np.float32)
b = np.fromfile(sys.argv[2] + '.s16', np.int16).astype(np.float32); n = 48000 // 4
def env(x): x = x[:len(x) // 480 * 480].reshape(-1, 480); return np.sqrt(((x - x.mean(1, keepdims=True)) ** 2).mean(1))
ea, eb = env(a), env(b); m = min(len(ea), len(eb)) - 60
lag = max(range(-30, 31), key=lambda k: np.corrcoef(ea[30:m], eb[30 + k:m + k])[0, 1]); s = lag * 480
r = []; lev = []
for i in range(n * 4, min(len(a), len(b)) - 2 * n, n):
    x, y = a[i:i + n], b[i + s:i + s + n]
    if x.std() < 30 or y.std() < 30: continue
    X, Y = (np.log1p(np.convolve(np.abs(np.fft.rfft(v * np.hanning(n)))[8:3000], np.ones(8), 'same')) for v in (x, y))
    r.append(np.corrcoef(X, Y)[0, 1]); lev.append(20 * np.log10(y.std() / x.std()))
print(f'{len(r)} pieces with sound, core {lag * 10} ms from MAME, spectrum correlation median {np.median(r):.3f} lowest {min(r):.3f}, '
      f'level difference {np.median(lev):.1f} dB (10-90 %: {np.percentile(lev, 10):.1f} to {np.percentile(lev, 90):.1f}); core peak {np.abs(b).max():.0f}')
