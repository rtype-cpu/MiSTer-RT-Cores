#!/usr/bin/env python3
"""compare_run.py <mame folder> <simulation folder>: saved numbers of one run.
screen  picture as the beam draws it    drawn  picture from memory in one go, as MAME draws
memory in its parts    writes  to the sound registers and the latch    sound  the samples"""
import glob, os, re, sys, wave
import numpy as np
M, S = sys.argv[1:3]
R = {}
def add(k, n, d): R.setdefault(k, []).append((n, int(d)))
def load(f, k): return np.fromfile(f, np.uint8).reshape(-1, k)
PARTS = [('ram', 0, 0x680), ('stack', 0x680, 0x800), ('characters', 0x800, 0xC00), ('colours', 0xC00, 0x1000), ('stones', 0x1000, 0x1100), ('latch', 0x1100, 0x1108)]
used = 0
for f in sorted(glob.glob(M + '/f*.ram')):
    n = int(re.search(r'f(\d+)\.ram', f)[1]); g = f'{S}/f_{n:05d}.ram'
    if not os.path.exists(g): continue
    x, y = np.fromfile(f, np.uint8), np.fromfile(g, np.uint8)
    for k, a, b in PARTS: add(k, n, (x[a:b] != y[a:b]).sum())
    used |= int(np.bitwise_or.reduce(x[0xC00:0x1000]))
    p = f[:-3] + 'pix'
    if os.path.exists(p):
        a = load(p, 4)[:57344, 2::-1]
        for k, e in (('screen', 'rgb'), ('drawn', 'ren')): add(k, n, (a != load(g[:-3] + e, 3)).any(1).sum())
for k, r in R.items():
    bad = [t for t in r if t[1]]
    print(f'{k}: {len(r) - len(bad)} of {len(r)} equal' + (f', differ (frame, count): {bad[:6]} most {max(b[1] for b in bad)}' if bad else ''))
print(f'colour bits used {used:02X}')
def writes(f):
    r = {}
    for l in open(f):
        t = l.split(); r.setdefault(t[1], []).append((float(t[0]), t[2]))
    return r
A, B = writes(M + '/writes.log'), writes(S + '/writes.log'); end = min(max(t[-1][0] for t in q.values()) for q in (A, B)); tot = same = 0; worst = 0.; out = []
for r in sorted(set(A) | set(B)):
    a, b = ([t for t in q.get(r, []) if t[0] < end - .02] for q in (A, B)); m = min(len(a), len(b)); s = next((i for i in range(m) if a[i][1] != b[i][1]), m)
    tot += max(len(a), len(b)); same += s; worst = max([worst] + [abs(a[i][0] - b[i][0]) for i in range(s)])
    if s < max(len(a), len(b)): out.append(f'{r}: {s} of {len(a)}/{len(b)}' + (f' from {a[s][0]:.3f} s' if s < len(a) else ''))
print(f'writes: {same} of {tot} equal in order, at most {worst*1000:.3f} ms apart', *out[:8], sep='\n  ' if out else '')
wv = glob.glob(M + '/*.wav'); sm = glob.glob(S + '/*.s16')
if wv and sm:
    w = wave.open(wv[0]); a = np.frombuffer(w.readframes(w.getnframes()), np.int16).reshape(-1, w.getnchannels())[:, 0].astype(float)
    b = np.fromfile(sm[0], np.int16).astype(float); n = min(len(a), len(b)); T = 48000; res = []
    for i in range(0, n - T, T):
        x, y = a[i:i+T], b[i:i+T]
        if x.std() < 30 and y.std() < 30: continue
        c = np.fft.irfft(np.fft.rfft(x - x.mean(), 2 * T) * np.conj(np.fft.rfft(y - y.mean(), 2 * T))); c /= max(1., np.sqrt(((x - x.mean()) ** 2).sum() * ((y - y.mean()) ** 2).sum()))
        d = int(np.argmax(c)); res.append((i // T, c[d], d if d < T else d - 2 * T, y.std() / max(1., x.std())))
    if res: print(f'sound: {len(res)} seconds, likeness worst {min(r[1] for r in res):.3f} middle {np.median([r[1] for r in res]):.3f}, level x{np.median([r[3] for r in res]):.3f}, shift {min(r[2] for r in res)} to {max(r[2] for r in res)} samples; worst seconds {[(r[0], round(r[1], 2)) for r in sorted(res, key=lambda r: r[1])[:5]]}')
