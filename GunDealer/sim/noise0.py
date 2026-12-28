#!/usr/bin/env python3
"""noise0.py <log prefix> <mame prefix> <tb prefix> [<tb prefix> ...] : sound while the SSG plays noise with period 0.
The moments come from the writes to the chip. Prints the level of each band there, core against MAME."""
import sys, wave
import numpy as np
L, M = sys.argv[1:3]; T = sys.argv[3:]; R = 48000; C = 6e6
r = [0] * 16; a = 0; runs = []; tone0 = []; on = ton = None; n = 0; lv = {}
def state():
    v = [r[8 + i] for i in range(3)]; loud = [bool(x & 31) for x in v]
    return (r[6] & 31) == 0 and any(loud[i] and not r[7] >> (3 + i) & 1 for i in range(3)), any(loud[i] and not r[7] >> i & 1 and not (r[2 * i] | (r[2 * i + 1] & 15) << 8) for i in range(3))
end = 0
for l in open(L + '.log'):
    t, k, p, d = l.split(); t = int(t) / C; end = t
    if k != 'ym': continue
    if not int(p, 16) & 1: a = int(d, 16); continue
    if a > 13: continue
    r[a] = int(d, 16); s, z = state()
    if s: 
        for i in range(3):
            if not r[7] >> (3 + i) & 1 and r[8 + i] & 31: lv[r[8 + i] & 31] = lv.get(r[8 + i] & 31, 0) + 1
    if s and on is None: on = t
    if not s and on is not None: runs.append((on, t)); on = None
    if z and ton is None: ton = t
    if not z and ton is not None: tone0.append((ton, t)); ton = None
if on is not None: runs.append((on, end))
if ton is not None: tone0.append((ton, end))
print(f'{end:.0f} s: noise with period 0 {len(runs)} times, together {sum(b - a for a, b in runs):.1f} s, volumes {sorted(lv)}; tone with period 0 {len(tone0)} times, {sum(b - a for a, b in tone0):.1f} s')
w = wave.open(M + '.wav'); y = np.frombuffer(w.readframes(w.getnframes()), '<i2').reshape(-1, w.getnchannels())[:, 0]
X = [np.fromfile(p + '.s16', '<i2') for p in T]; N = 1024; W = np.hanning(N); F = np.fft.rfftfreq(N, 1 / R)
m = min(map(len, X + [y])); k = np.zeros(m // N, bool); q = np.ones(m // N, bool)
for s, e in runs: k[int(np.ceil(s * R / N)):int(e * R / N)] = 1; q[int(s * R / N):int(np.ceil(e * R / N)) + 1] = 0
g = [np.std(y[:m].astype('f4')) / np.std(x[:m].astype('f4')) for x in X]
sp = lambda v, k: (np.abs(np.fft.rfft(v[:m // N * N].reshape(-1, N)[k].astype('f4') * W)) ** 2)
bands = ((20, 1000), (1000, 3000), (3000, 6000), (6000, 10000), (10000, 15000), (15000, 20000))
for name, sel in (('during it', k), ('otherwise', q)):
    if not sel.any(): print(name, 'no whole block'); continue
    Y = sp(y, sel); print(f'{name}: {sel.sum()} blocks of 21 ms')
    for p, x, gg in zip(T, X, g):
        Z = sp(x, sel) * gg ** 2; b = lambda P, lo, hi: P[:, (F >= lo) & (F < hi)].sum(1)
        print(f'  {p}: ' + ', '.join(f'{lo}-{hi} Hz sum {10 * np.log10(b(Z, lo, hi).sum() / b(Y, lo, hi).sum()):+.1f} median {np.median(10 * np.log10((b(Z, lo, hi) + 1) / (b(Y, lo, hi) + 1))):+.1f}' for lo, hi in bands) + ' dB')
    print('  MAME share: ' + ', '.join(f'{lo}-{hi} {Y[:, (F >= lo) & (F < hi)].sum() / Y.sum() * 100:.2f} %' for lo, hi in bands))
