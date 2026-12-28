#!/usr/bin/env python3
"""compare.py <tb prefix> <mame prefix> [picture.png] : saved numbers of one run.

MAME draws the whole picture at once at the end of the frame, the board draws it
line by line. When the program changes the screen meanwhile, the board shows part
of the old and part of the new picture. Such frames are counted as "mid-picture":
every pixel is the one of this MAME frame or of the one before or after.
"""
import sys, wave, gzip
import numpy as np
A, B = sys.argv[1:3]; W, H = 256, 240; FROM = int(next((a[5:] for a in sys.argv if a.startswith('from=')), 0)); EV = int(next((a[6:] for a in sys.argv if a.startswith('every=')), 1))
ST = int(next((a[5:] for a in sys.argv if a.startswith('step=')), 0))
PARTS = (('text', 0, 0x2000), ('layer 1', 0x2000, 0x2800), ('layer 2', 0x2800, 0x3000), ('colour', 0x3000, 0x3800), ('colour 2', 0x3800, 0x4000), ('sprite', 0x4000, 0x4800), ('work', 0x4800, 0x8800)); R = 0x8800
class Pics:                       # pictures as 24 bit numbers, read one after the other
    def __init__(s, p, mame): s.p = p; s.m = mame; s.idx = np.loadtxt(p + '.idx', int, ndmin=1)[(FROM + (ST > 0) if mame else 0)::max(ST, 1) if mame else 1]; s.rewind()
    def rewind(s): s.f = gzip.open(s.p + '.raw.gz'); s.n = -1; s.c = {}
    def next(s):
        z = W * H * 4; d = s.f.read(z)
        if len(d) < z: return None
        s.n += 1
        return np.frombuffer(d, '<u4').reshape(H, W) & 0xFFFFFF
    def get(s, k):
        while s.n < k: v = s.next(); s.c[s.n] = v
        for q in [q for q in s.c if q < k - 80]: del s.c[q]
        return s.c[k]
a, b = Pics(A, 0), Pics(B, 1)
def hashes(p):
    o = []
    while (x := p.next()) is not None: o.append(hash(x.tobytes()))
    p.rewind(); return o
ha, hb = hashes(a), hashes(b); ia, ib = a.idx, b.idx; n = min(len(ia), len(ib))
def equal(d): return sum(ha[ia[i]] == hb[ib[i + d]] for i in range(max(1, -d), min(n, len(ib) - d)))
off = 0 if ST else max(range(-4, 5), key=lambda d: (equal(d), -abs(d)))
idx = [i for i in range(1, len(ia)) if 1 <= i + off < len(ib)]
pick = {idx[len(idx) * k // 6] for k in range(1, 6)}; show = []
eq = mid = 0; rest = []; mids = []
for i in idx:
    j = i + off
    if i in pick: show.append((a.get(ia[i]).copy(), b.get(ib[j]).copy()))
    if ha[ia[i]] == hb[ib[j]]: eq += 1; continue
    lo = max(j - 1, 0); m0 = b.get(ib[lo]); y = b.get(ib[j]); m1 = b.get(ib[min(j + 1, len(ib) - 1)]); x = a.get(ia[i])
    c = int(((x != y) & (x != m0) & (x != m1)).sum())
    if c:
        rest.append((i, c))
        if len(rest) == 1: show.append((x.copy(), y.copy()))
    else: mid += 1; mids.append((i, int((x != y).sum())))
rest = [(i * max(ST, 1) + FROM, c) for i, c in rest]; mids = [(i * max(ST, 1) + FROM, c) for i, c in mids]
print(f'  pictures: {len(idx)} frames, offset {off}, distinct {len(ha)}/{len(hb)}, equal {eq}, mid-picture {mid} {mids[:5]}, other {len(rest)} {rest[:8]}')
if sys.argv[-1].endswith('.png'):
    from PIL import Image
    f = lambda q: np.rot90(np.stack([q >> 16 & 255, q >> 8 & 255, q & 255], -1).astype(np.uint8), -1)
    Image.fromarray(np.vstack([np.hstack([f(s[k]) for s in show]) for k in (0, 1)])).save(sys.argv[-1])
if 'pics' in sys.argv: sys.exit()
def ram(p):
    x = np.frombuffer(gzip.open(p + '.ram.gz').read(), np.uint8); return x[:len(x) // R * R].reshape(-1, R)
ma, mb = ram(A), ram(B)[-(-FROM // EV):]; k = min(len(ma), len(mb))
for name, u, v in PARTS:
    q = ma[1:k, u:v] != mb[1:k, u:v]; d = np.nonzero(q.any(1))[0]; w = np.nonzero(q.any(0))[0]
    print(f'  {name} memory: {k - 1 - len(d)} of {k - 1} equal' + (f', first {[(int(i + 1 - (-FROM // EV)) * EV, int(q[i].sum())) for i in d[:3]]} at ' + ' '.join(f'{z:04x}' for z in w[:10]) + (' ...' if len(w) > 10 else '') if len(d) else ''))
START = FROM * 835584
def writes(p, kind):
    r = [l.split() for l in open(p + '.log')]; r = [(int(t[0]), t[2] + ':' + t[3]) for t in r if len(t) == 4 and t[1] == kind]; return [t for t in r if t[0] > START]
for q in ('main', 'snd'):
    x, y = writes(A, q), writes(B, q)
    m = min(len(x), len(y)); s = next((i for i in range(m) if x[i][1] != y[i][1]), m)
    dt = [(x[i][0] - y[i][0]) / 48000 for i in range(s)]
    print(f'  {q} writes: first {s} of {m} equal, time difference {min(dt, default=0):.3f} to {max(dt, default=0):.3f} ms' + (f', then {[z[1] for z in x[s:s+4]]} for {[z[1] for z in y[s:s+4]]} in frame {x[s][0] // 835584}' if s < m else ''))
w = wave.open(B + '.wav'); y = np.frombuffer(w.readframes(w.getnframes()), '<i2').reshape(-1, w.getnchannels())[START // 1000:, 0].astype(float)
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
