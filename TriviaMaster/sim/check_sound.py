#!/usr/bin/env python3
"""check_sound.py <simulation folder>: pitch of the recorded sound against the notes the program asked for"""
import sys, numpy as np
D = [478,451,426,402,379,358,338,319,301,284,268,253,239]
d = sys.argv[1]; s = np.fromfile(d + '/audio.s16', '<i2').astype(float)
w = [(int(t[1]), t[2], int(t[3], 16)) for t in (l.split() for l in open(d + '/log.txt')) if t[0] == 'm' and t[2] in ('a000', 'a800')]
print('longest', len(s) / 48000, 's, peak', int(abs(s).max()), 'rms', int(s.std()))
def peaks(x):
    n = 1 << 17; f = abs(np.fft.rfft(x * np.hanning(len(x)), n)); f[:200] = 0; return f, 48000 / n
good = bad = 0; tone = []
for reg in ('a800', 'a000'):
    e = [x for x in w if x[1] == reg]; e = [x for i, x in enumerate(e) if i == 0 or x[2] != e[i - 1][2]]
    for (t, _, v), (t2, _, _) in zip(e, e[1:] + [(int(len(s) / 48000 * 3e6), 0, 0)]):
        dt = (t2 - t) / 3e6
        if reg == 'a800':
            if v & 15 > 12 or dt < .06: continue
            q = [375e3, 750e3, 1.5e6, 1.5e6][v >> 6] / D[v & 15] / 2                    # 16 foot
        else:
            if v & 15 == 15 or dt < .02: continue
            q = 7812.5 / 2 / (16 - (v & 15))
        x = s[int(t / 3e6 * 48000) + 100:int(min(t2, t + 6e5) / 3e6 * 48000)]
        f, r = peaks(x); band = lambda c: f[int(c * .97 / r):int(c * 1.03 / r) + 2]
        i = int(c0) if (c0 := q * .97 / r) else 0; p = (i + band(q).argmax()) * r
        ok = abs(p / q - 1) < .012 and band(q).max() > .15 * f.max(); good += ok; bad += not ok
        if not ok and bad < 9: print(f'  {reg} {v:02x} at {t/3e6:.2f} s for {dt:.3f} s: expected {q:.1f} Hz, found {p:.1f}, strongest {f.argmax()*r:.1f}')
print('notes with the right pitch', good, 'others', bad)
