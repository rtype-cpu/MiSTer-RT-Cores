#!/usr/bin/env python3
"""loud.py <tb prefix> <mame prefix> [from s] [to s] : loudness of the core and of MAME's SN76496 over time.
MAME's Donkey Kong part (OUT0.wav, a run with the SN76496 off) is taken out; the numbers with it are shown too."""
import sys, wave
import numpy as np
A, B = sys.argv[1:3]; a, b = (float(v) for v in (sys.argv[3:5] or (0, 1e9))); R = 48000
def rd(p): w = wave.open(p); return np.frombuffer(w.readframes(w.getnframes()), '<i2').reshape(-1, w.getnchannels())[:, 0].astype(float)
x, y, z = np.fromfile(A + '.s16', '<i2').astype(float), rd(B + '.wav'), rd(B + '0.wav'); c = min(map(len, (x, y, z))); s = slice(int(a * R), min(c, int(b * R))); ac = lambda v: v - np.convolve(np.pad(v, (480, 480), 'edge'), np.ones(961) / 961, 'valid')
x, dk, y = ac(x[:c])[s], ac(z[:c])[s], (ac(y[:c]))[s]; sn = y - dk
fr = lambda v, n: v[:len(v) // n * n].reshape(-1, n); rms = lambda v, n: np.sqrt((fr(v, n) ** 2).mean(1)); cr = lambda p, q: (p * q).sum() / np.sqrt((p * p).sum() * (q * q).sum() + 1e-9)
sp = lambda v: np.abs(np.fft.rfft(fr(v, 4096) * np.hanning(4096)))[:, 2:1700]
print(f'{len(x) / R:.1f} s: rms core {x.std():.1f}, MAME SN76496 {sn.std():.1f}, Donkey Kong part {dk.std():.1f}')
print(f'spectrum: against the SN76496 {cr(sp(x), sp(sn)):.4f}, against everything MAME plays {cr(sp(x), sp(y)):.4f}')
g = sn.std() / x.std()
for n, t in ((R // 20, '50 ms'), (R, '1 s')):
    p, q = rms(x, n) * g, rms(sn, n); on = np.maximum(p, q) > 0.05 * q.max(); d = 20 * np.log10(np.maximum(p[on], 1) / np.maximum(q[on], 1))
    print(f'loudness in steps of {t}: {on.sum()} of {len(on)} with sound, likeness {np.corrcoef(p, q)[0, 1]:.4f}, difference mean {d.mean():+.2f} dB, 95 % within {np.percentile(np.abs(d), 95):.2f} dB, largest {np.abs(d).max():.2f} dB; one silent, the other not: {int(((p > 0.05 * q.max()) != (q > 0.05 * q.max())).sum())}')
F = np.fft.rfftfreq(4096, 1 / R)[2:1700]; P, Q = (sp(x) ** 2).sum(0) * g * g, (sp(sn) ** 2).sum(0)
print('bands: ' + ', '.join(f'{lo}-{hi} Hz {10 * np.log10(P[(F >= lo) & (F < hi)].sum() / Q[(F >= lo) & (F < hi)].sum()):+.2f} dB ({Q[(F >= lo) & (F < hi)].sum() / Q.sum() * 100:.0f} %)' for lo, hi in ((20, 200), (200, 500), (500, 1000), (1000, 2000), (2000, 5000), (5000, 10000), (10000, 19900))))
