#!/usr/bin/env python3
"""levels.py <tb prefix> <mame prefix> : how loud music and samples are in MAME, for core = 1, from the parts where only one of them plays"""
import sys, wave
import numpy as np
A, B = sys.argv[1:3]
w = wave.open(B + '.wav'); y = np.frombuffer(w.readframes(w.getnframes()), '<i2').reshape(-1, w.getnchannels())[:, 0].astype(float)
x = np.fromfile(A + '.s16', '<i2').astype(float); m = min(len(x), len(y)) // 800; x, y = x[:m * 800].reshape(m, 800), y[:m * 800].reshape(m, 800)
play = np.zeros(m + 2, bool); on = False; last = 0
for l in open(A + '.log'):
    t = l.split()
    if t[1] == 'bank':
        f = min(int(t[0]) // 800000, m); v = not int(t[3], 16) & 8
        if on: play[last:f + 1] = True
        if v: play[f] = True
        on, last = v, f
play = play[:m] | np.roll(play[:m], 1) | np.roll(play[:m], -1); sx, sy = x.std(1), y.std(1)
for n, k in (('music only', ~play & (sy > 30)), ('with samples', play & (sy > 30))):
    if k.sum() < 5: print(n, k.sum(), 'pictures'); continue
    r = sy[k] / np.maximum(sx[k], 1); c = [np.corrcoef(a, b)[0, 1] for a, b in zip(x[k], y[k])]
    print(f'{n}: {k.sum()} pictures, MAME / core {np.sqrt((sy[k]**2).sum() / (sx[k]**2).sum()):.3f}, middle {np.median(r):.3f}, 10% {np.quantile(r, .1):.3f}, 90% {np.quantile(r, .9):.3f}; waveform {np.median(c):.3f}')
