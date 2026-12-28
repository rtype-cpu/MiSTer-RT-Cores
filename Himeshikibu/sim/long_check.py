#!/usr/bin/env python3
"""long_check.py <MAME folder> <core prefix> [address]: a long run of the core (check=, log=, every=) next to MAME's (CHECK=1).
Restarts, interrupts asked for and taken, the program's memory and port writes, silences longer than MAME's."""
import glob, os, sys, wave
import numpy as np
cap, sim = sys.argv[1:3]
C = np.loadtxt(sim + '.chk', dtype=int); M = np.loadtxt(cap + '/check.txt', dtype=int); n = min(len(C), len(M) - 1)
t = C[:, 1:12].sum(0); m = M[:, 1:].sum(0)
print(f'{len(C)} pictures, {len(C) / 59.186:.1f} s; MAME {len(M)}')
print(f'main interrupt: asked {t[0]}, taken {t[2]}, still waiting at the next one {t[1]}; program at 0038 {t[3]} (MAME {m[0]}), pictures without exactly one after the start: {(C[20:, 3] != 1).sum()} (MAME {(M[20:, 1] != 1).sum()})')
print(f'main program from 0000: {t[4]} (MAME {m[1]})')
print(f'sound codes sent {t[5]}, program at 0066 {t[6]} (MAME {m[2]}); timer interrupt: asked {t[7]}, taken {t[8]}, program at 0038 {t[9]} (MAME {m[3]}); sound program from 0000: {t[10]} (MAME {m[4]})')
g = C[C[:, 9] == 0, 0]; r = np.split(g, np.where(np.diff(g) != 1)[0] + 1) if len(g) else []
print('longest time without a timer interrupt:', max(map(len, r), default=0), 'pictures')
from lib import mame_picture, ppm
same = []; bad = []; work = []; pic = []; pbad = []
for f in sorted(glob.glob(sim + '_[0-9]*.ram')):
    k = int(f[-9:-4]); a = np.fromfile(f, np.uint8); q = f'{cap}/f{k + 1:05d}.ram'
    if k < 100 or not os.path.exists(q): continue
    b = np.fromfile(q, np.uint8); now = b[0x4004:0x4804]
    d = int((a[0x2000:0x2160] != b[0x2000:0x2160]).sum() + (a[0x3000:0x4004] != b[0x3000:0x4004]).sum() + (a[0x2800:0x3000] != now).sum()); same.append(d == 0); bad += [(k, d)] * (d > 0)
    work.append(int((a[:0x2000] != b[:0x2000]).sum()))
    if (now == b[0x2800:0x3000]).all():
        x = int((ppm(f[:-3] + 'ppm') != mame_picture(q[:-3] + 'pix')).any(axis=2).sum()); pic.append(x == 0); pbad += [(k, x)] * (x > 0)
print(f'every 100th picture: sprites, background, colours and scroll equal in {sum(same)} of {len(same)} {bad[:9]}; work memory: at most {max(work)} of 8192 bytes differ; pictures equal {sum(pic)} of {len(pic)} (the others change colours just then), dots of the rest: {pbad[:20]}')
def ev(f):
    p, y = [], []
    for l in open(f):
        x = l.split()
        (y if x[1] == 'ym' else p).append((float(x[0]), x[-2], x[-1]))
    return p, y
(a, ya), (b, yb) = ev(cap + '/writes.txt'), ev(sim + '.log')
for name, u, v in (('port', a, b), ('sound chip', ya, yb)):
    k = min(len(u), len(v)); s = next((i for i in range(k) if u[i][1:] != v[i][1:]), k)
    print(f'{name} writes: first {s} of {k} equal (MAME {len(u)}, core {len(v)})' + (f', to {v[s - 1][0]:.1f} s' if s else ''))
dt = np.array([y[0] - x[0] for x, y in zip(a, b)]); print(f'port writes, time from MAME: {dt.min() * 1000:.2f} to {dt.max() * 1000:.2f} ms')
for reg in ('28', '27'):
    k = [[e[0] for e in y if e[1] == reg and (reg == '27' or int(e[2], 16) & 0xf0)] for y in (ya, yb)]
    print({'28': 'notes begun', '27': 'timer writes'}[reg] + f': MAME {len(k[0])}, core {len(k[1])}; longest time between two: MAME {max(np.diff(k[0]), default=0):.2f} s, core {max(np.diff(k[1]), default=0):.2f} s')
def quiet(x, rate):              # silences of more than 0.1 s, in blocks of 10 ms
    b = x[:len(x) // (rate // 100) * (rate // 100)].reshape(-1, rate // 100).astype(int); q = (b.max(1) - b.min(1)) < 60
    e = np.flatnonzero(np.diff(np.concatenate([[0], q, [0]]))); return [(i / 100, j / 100) for i, j in zip(e[::2], e[1::2]) if j - i > 10]
w = wave.open(cap + '/mame.wav'); x = np.frombuffer(w.readframes(w.getnframes()), np.int16).reshape(-1, w.getnchannels())[:, 0]
c = np.fromfile(sim + '.s16', np.int16); end = min(len(x) / w.getframerate(), len(c) / 48000)
qm, qc = ([(i, min(j, end)) for i, j in q if i < end] for q in (quiet(x, w.getframerate()), quiet(c, 48000)))
print(f'silences over 0.1 s: MAME {len(qm)}, {sum(j - i for i, j in qm):.1f} s, longest {max((j - i for i, j in qm), default=0):.2f} s; core {len(qc)}, {sum(j - i for i, j in qc):.1f} s, longest {max((j - i for i, j in qc), default=0):.2f} s')
more = []
for i, j in qc:
    o = max((q - p for p, q in qm if p < j and q > i), default=0)
    if j - i > o + 0.1: more.append((i, round(j - i, 2), round(o, 2)))
print(f'longer than the one of MAME at the same time by more than 0.1 s: {len(more)} (start, length, MAME\'s): {more[:20]}')
