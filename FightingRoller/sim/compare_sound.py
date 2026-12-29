#!/usr/bin/env python3
"""compare_sound.py <MAME wav> <core s16>    Loudness in steps of 50 ms, for each side: how alike, and the ratio.
Also the spectrum of the whole run."""
import sys, wave
import numpy as np
w = wave.open(sys.argv[1]); assert w.getnchannels() == 2 and w.getframerate() == 48000
m = np.frombuffer(w.readframes(w.getnframes()), '<i2').reshape(-1, 2).astype(float)
c = np.fromfile(sys.argv[2], '<i2'); c = c[:len(c) // 2 * 2].reshape(-1, 2).astype(float)
n = min(len(m), len(c)) // 2400 * 2400
for k, side in enumerate(('left', 'right')):
    a, b = m[:n, k], c[:n, k]; a, b = a - a.mean(), b - b.mean()
    ea, eb = [np.sqrt(((x.reshape(-1, 2400) - x.reshape(-1, 2400).mean(1)[:, None]) ** 2).mean(1)) for x in (a, b)]
    on = ea > ea.max() * .02
    fa, fb = [np.array([np.sqrt((p[i:j] ** 2).sum()) for i, j in ((100, 300), (300, 1000), (1000, 3000), (3000, 8000))]) for p in (np.abs(np.fft.rfft(x))[::max(1, n // 48000)] for x in (a, b))]
    r = eb[on] / ea[on]
    print(f'{side}: {n / 48000:.0f} s, {on.sum() / 20:.1f} s with sound, loudness curve {np.corrcoef(ea, eb)[0, 1]:.4f}, core/MAME {np.median(r):.2f} (10-90%: {np.percentile(r, 10):.2f}-{np.percentile(r, 90):.2f}), peak core {np.abs(b).max():.0f}')
    q = np.quantile(ea[on], [0, .25, .5, .75, 1]); z = [np.median(r[(ea[on] >= q[i]) & (ea[on] <= q[i + 1])]) for i in range(4)]
    print('  core/MAME from the softest quarter to the loudest: ' + ', '.join(f'{x:.2f}' for x in z) + f'; softest block {20 * np.log10(ea[on].min() / ea.max()):.0f} dB')
