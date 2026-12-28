#!/usr/bin/env python3
"""Compares the sound of one run with MAME's (run_caps.sh with WAV=1).
usage: compare_sound.py <MAME .wav> <simulation .s16> [seconds]
Both 48 kHz. Prints the level difference per second, in seven tone bands, and
how alike the spectra are (1 = the same), after one common gain."""
import sys, wave
import numpy as np
w = wave.open(sys.argv[1]); R = w.getframerate(); assert R == 48000, R
m = np.frombuffer(w.readframes(w.getnframes()), np.int16).reshape(-1, w.getnchannels()).mean(1)
s = np.fromfile(sys.argv[2], np.int16).astype(float)
n = min(len(m), len(s), int(float(sys.argv[3]) * R) if len(sys.argv) > 3 else 1 << 40); m, s = m[:n], s[:n]
def spec(x):                       # 4096 samples a step, half overlapping, 11.7 Hz a line
    f = np.lib.stride_tricks.sliding_window_view(x, 4096)[::2048]
    return np.stack([np.abs(np.fft.rfft((b - b.mean()) * np.hanning(4096))) ** 2 for b in f])
M, S = spec(m), spec(s); F = np.fft.rfftfreq(4096, 1 / R); keep = F >= 40   # below: the DC step of each output
M, S = M[:, keep], S[:, keep]; F = F[keep]; gain = M.sum() / S.sum(); S *= gain
db = lambda a, b: 10 * np.log10((a + 1e-9) / (b + 1e-9)); floor = M.sum(1).max() * 1e-6
sec = (np.arange(len(M)) * 2048 / R).astype(int); D, quiet = [], 0
for k in range(sec.max() + 1):
    a, b = S[sec == k].sum(), M[sec == k].sum(); c = floor * (sec == k).sum()
    if a < c and b < c: quiet += 1
    else: D.append((abs(db(a + c, b + c)), k))
print(f'{n / R:.0f} s, common gain {10 * np.log10(gain):+.2f} dB; {len(D)} seconds with sound, {quiet} silent in both')
print('loudness per second: average difference %.2f dB, largest %.2f dB (second %d)' % (np.mean([d for d, _ in D]), *max(D)))
E = [40, 150, 400, 1000, 2500, 5000, 10000, 20000]
print('bands: ' + ', '.join(f'{a}-{b} Hz {db(S[:, (F >= a) & (F < b)].sum(), M[:, (F >= a) & (F < b)].sum()):+.2f} dB' for a, b in zip(E, E[1:])))
loud = (M.sum(1) > floor * 100) & (S.sum(1) > floor * 100); a, b = np.sqrt(M[loud]), np.sqrt(S[loud])
c = (a * b).sum(1) / np.sqrt((a * a).sum(1) * (b * b).sum(1))
print('likeness of the spectrum: whole run %.4f, per 43 ms step average %.4f, lowest %.4f' % ((lambda x, y: x @ y / np.sqrt((x @ x) * (y @ y)))(np.sqrt(M.mean(0)), np.sqrt(S.mean(0))), c.mean(), c.min()))
