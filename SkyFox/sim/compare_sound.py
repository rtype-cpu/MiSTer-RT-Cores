#!/usr/bin/env python3
"""compare_sound.py <mame.wav> <core .s16> : loudness in windows of 50 ms and spectrum, MAME against the core"""
import sys, wave
import numpy as np
w = wave.open(sys.argv[1]); a = np.frombuffer(w.readframes(w.getnframes()), np.int16).reshape(-1, w.getnchannels())[:, 0].astype(float)
b = np.fromfile(sys.argv[2], np.int16).astype(float)
n = min(len(a), len(b)); a, b = a[:n], b[:n]
def hp(x):                      # the core's coupling capacitor, for MAME
    y = np.zeros_like(x); m = 0.0; k = 1 - np.exp(-2 * np.pi * 8.7 / 48000)
    for i, v in enumerate(x): m += k * (v - m); y[i] = v - m
    return y
a = hp(a); W = 2400; k = n // W
A = np.sqrt((a[:k * W].reshape(k, W) ** 2).mean(1)); B = np.sqrt((b[:k * W].reshape(k, W) ** 2).mean(1))
use = A > 100
print(f'{n / 48000:.1f} s, {use.sum()} windows with sound, highest MAME {abs(a).max():.0f} core {abs(b).max():.0f}')
if use.sum():
    r = B[use] / A[use]; print('loudness core / MAME: median %.3f, 5%% %.3f, 95%% %.3f' % tuple(np.percentile(r, (50, 5, 95))), ' correlation of the loudness %.4f' % np.corrcoef(A, B)[0, 1])
    SA = sum(abs(np.fft.rfft(a[i * W:(i + 1) * W] * np.hanning(W))) ** 2 for i in range(k)); SB = sum(abs(np.fft.rfft(b[i * W:(i + 1) * W] * np.hanning(W))) ** 2 for i in range(k))
    f = np.fft.rfftfreq(W, 1 / 48000)
    print('dB core - MAME per band: ' + ', '.join(f'{lo}-{hi} Hz {10 * np.log10(SB[(f >= lo) & (f < hi)].sum() / SA[(f >= lo) & (f < hi)].sum()):+.1f}' for lo, hi in ((40, 125), (125, 250), (250, 500), (500, 1000), (1000, 2000), (2000, 4000), (4000, 8000), (8000, 16000))))
