#!/usr/bin/env python3
"""sound.py MAME_PREFIX CORE_PREFIX: times of the sound writes, and the two recordings"""
import sys, wave
import numpy as np
m, c = sys.argv[1:3]
R = lambda p: [l.split() for l in open(p + '.wr') if ' s ' in l]
a, b = R(m), R(c); n = min(len(a), len(b)); d = np.array([float(y[4]) - float(x[4]) for x, y in zip(a[:n], b[:n])]); d -= d[0]
print(f'{n} sound writes, times drift by {d.min()*1e6:.0f} to {d.max()*1e6:.0f} us')
w = wave.open(m + '.wav'); r = w.getframerate(); x = np.frombuffer(w.readframes(w.getnframes()), '<i2').reshape(-1, w.getnchannels())[:, 0].astype(float)
y = np.fromfile(c + '.s16', '<i2').astype(float); ry = 21190000 / 441
t = np.arange(0, len(y) / ry, 1 / r); y = np.interp(t, np.arange(len(y)) / ry, y)
hp = lambda s: s - np.convolve(s, np.ones(961) / 961, 'same')
x, y = hp(x), hp(y); n = min(len(x), len(y)); x, y = x[:n], y[:n]
off = int(round((float(b[0][4]) - float(a[0][4])) * r)); y = y[max(off, 0):]; x = x[max(-off, 0):]; n = min(len(x), len(y)); x, y = x[:n], y[:n]
# The timers of the motors run free, so the waves have no common phase: compare the loudness of every
# state of port A and the bands (Hz) of the spectrum in it
def bands(s, B=(20, 60, 100, 170, 300, 500, 1000, 2000, 5000, 10000)):
    h = np.hanning(4096); P = 0; f = np.fft.rfftfreq(4096, 1 / r)
    for i in range(0, len(s) - 4095, 2048): P = P + np.abs(np.fft.rfft(s[i:i + 4096] * h)) ** 2
    return [np.sqrt(P[(f >= p) & (f < q)].sum() * 2 / (h ** 2).sum() / 4096 / max(1, (len(s) - 2048) // 2048)) for p, q in zip(B, B[1:])]
st, reg, pa, pb = [], None, 0, 0
for l in a:
    if l[2] == '0': reg = int(l[3], 16)
    elif l[2] == '1' and reg in (14, 15):
        if reg == 14: pa = int(l[3], 16)
        else: pb = int(l[3], 16)
        if not st or st[-1][1:] != (pa, pb): st.append((float(l[4]), pa, pb))
seg = {}
for (t0, p, q), (t1, _, _) in zip(st, st[1:] + [(n / r, 0, 0)]):
    if t1 - t0 > .1: seg.setdefault((p, q), []).append((int(t0 * r), int(t1 * r)))
print('port A B, seconds, level MAME / core (dB), the same for each band')
for k, v in sorted(seg.items()):
    u, w = (np.concatenate([z[i:j] for i, j in v]) for z in (x, y)); db = lambda p, q: 20 * np.log10(max(p, .5) / max(q, .5))
    if len(u) > 4096 and u.std() > 5: print(f'{k[0]:02x} {k[1]:02x} {len(u)/r:5.1f} {u.std():6.0f} {w.std():6.0f} {db(u.std(), w.std()):5.1f} |', ' '.join(f'{db(p, q):5.1f}' for p, q in zip(bands(u), bands(w))))
