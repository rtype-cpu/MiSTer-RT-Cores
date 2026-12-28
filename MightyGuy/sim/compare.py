#!/usr/bin/env python3
"""compare.py <tb prefix> <mame prefix> [picture.png] : saved numbers of one run.

MAME draws the whole picture at once at the end of the frame, the board draws it
line by line. When the program changes the screen meanwhile, the board shows part
of the old and part of the new picture. Such frames are counted as "mid-picture":
every pixel is the one of this MAME frame or of the one before."""
import sys, wave
import numpy as np
A, B = sys.argv[1:3]; W, H, R = 256, 224, 9472
def load(p):
    return np.memmap(p + '.raw', '<u4', 'r').reshape(-1, H, W), np.loadtxt(p + '.idx', int, ndmin=1), np.memmap(p + '.ram', np.uint8, 'r').reshape(-1, R)
(ra, ia, ma), (rb, ib, mb) = load(A), load(B); M = 0xffffff
ha = [hash((x & M).tobytes()) for x in ra]; hb = [hash((x & M).tobytes()) for x in rb]
n = min(len(ia), len(ib))
def equal(d): return sum(ha[ia[i]] == hb[ib[i + d]] for i in range(max(0, -d), min(n, len(ib) - d)))
off = max(range(-4, 5), key=lambda d: (equal(d), -abs(d)))
idx = [i for i in range(1, len(ia)) if 1 <= i + off < len(ib)]
eq = mid = 0; rest = []
for i in idx:
    if ha[ia[i]] == hb[ib[i + off]]: eq += 1; continue
    x, y = ra[ia[i]] & M, rb[ib[i + off]] & M; d = x != y
    for k in (off - 1, off + 1):
        if 0 <= i + k < len(ib): d &= x != (rb[ib[i + k]] & M)
    c = int(d.sum())
    if c: rest.append((i, c))
    else: mid += 1
print(f'  pictures: {len(idx)} frames, offset {off}, distinct {len(ra)}/{len(rb)}, equal {eq}, mid-picture {mid}, other {len(rest)} {rest[:6]}')
for k, a, b in (('work', 0, 0xf80), ('stack', 0xf80, 0x1000), ('tile', 0x1000, 0x2000), ('text', 0x2000, 0x2400), ('sprite', 0x2400, 0x2500)):
    d = [(i, int((ma[i, a:b] != mb[i, a:b]).sum())) for i in range(1, n)]; d = [x for x in d if x[1]]
    w = np.unique(np.nonzero(ma[1:n, a:b] != mb[1:n, a:b])[1]) if d else []
    print(f'  {k} memory: {n - 1 - len(d)} of {n - 1} equal, first {d[:3]} at', ' '.join(f'{q:03x}' for q in w[:10]), '...' if len(w) > 10 else '')
def writes(p, kind):
    r = [l.split() for l in open(p + '.log')]; return [(int(t[0]), t[2] + t[3]) for t in r if t[1] == kind]
for k in ('main', 'snd'):
    a, b = writes(A, k), writes(B, k)
    if k == 'main': a, b = ([x for x in r if x[1][:2] != '45'] for r in (a, b))     # 45 takes no value
    if k == 'snd':     # without the endless question of the program whether the timer is done
        def f(r):       # 'register value' of the FM chip, and the sample player
            o, s = [], ['00', '00']
            for t, x in r:
                c = x[1] == '2' or x[1] == '3'
                if x[1] in '02': s[c] = x[2:]
                elif not c or (s[1] in ('11', '18', '32', '51', '52') and s[1] + x[2:] != '3205'): o.append((t, ('N' if c else 'Y') + s[c] + x[2:]))
            return o
        a, b = f(a), f(b); import collections; c, d = collections.Counter(x[1] for x in a), collections.Counter(x[1] for x in b)
        print(f'  sound chip writes: {len(a)}, mame {len(b)}, in both whatever the order {sum((c & d).values())}')
    m = min(len(a), len(b)); s = next((i for i in range(m) if a[i][1] != b[i][1]), m)
    dt = [(a[i][0] - b[i][0]) / 48000 for i in range(s)]
    print(f'  {k} port writes: first {s} of {m} equal, time difference {min(dt, default=0):.3f} to {max(dt, default=0):.3f} ms' + (f', then {[x[1] for x in a[s:s+4]]} for {[x[1] for x in b[s:s+4]]} in frame {a[s][0] // 800000}' if s < m else ''))
w = wave.open(B + '.wav'); y = np.frombuffer(w.readframes(w.getnframes()), '<i2').reshape(-1, w.getnchannels())[:, 0].astype(float)
x = np.fromfile(A + '.s16', '<i2').astype(float); m = min(len(x), len(y)); x, y = x[:m], y[:m]
def hp(v): c = np.cumsum(np.insert(np.pad(v, (480, 480), 'edge'), 0, 0)); return v - (c[961:] - c[:-961]) / 961
print(f'  sound: core peak {int(x.min())} to {int(x.max())}, mame {int(y.min())} to {int(y.max())}')
x, y = hp(x), hp(y)
if y.std() < 1: print(f'  sound: silent, core {x.std():.1f} mame {y.std():.1f}')
else:
    N = 1 << (2 * m - 1).bit_length(); c = np.fft.irfft(np.fft.rfft(y, N) * np.conj(np.fft.rfft(x, N)), N); c = np.concatenate([c[-4800:], c[:4800]]); o = int(np.argmax(c)) - 4800
    u, v = (x[:m - o], y[o:]) if o >= 0 else (x[-o:], y[:m + o])
    def sp(q):
        q = np.pad(q, (0, -len(q) % 4096)).reshape(-1, 4096) * np.hanning(4096); return np.abs(np.fft.rfft(q))[:, 2:1024]
    cr = lambda a, b: (a * b).sum() / np.sqrt((a * a).sum() * (b * b).sum())
    print(f'  sound: offset {o}, waveform {cr(u, v):.4f}, spectrum {cr(sp(u), sp(v)):.4f}, level mame/core {v.std() / u.std():.3f}')
if sys.argv[-1].endswith('.png'):
    from PIL import Image
    pick = [idx[len(idx) * k // 6] for k in range(1, 6)] + [i for i, _ in rest[:1]]
    f = lambda q: np.rot90(np.stack([q >> 16 & 255, q >> 8 & 255, q & 255], -1).astype(np.uint8), 1)
    Image.fromarray(np.vstack([np.hstack([f(ra[ia[i]]) for i in pick]), np.hstack([f(rb[ib[i + off]]) for i in pick])])).save(sys.argv[-1])
