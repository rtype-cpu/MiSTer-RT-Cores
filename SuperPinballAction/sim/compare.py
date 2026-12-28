#!/usr/bin/env python3
"""compare.py <tb prefix> <mame prefix> [picture.png] : saved numbers of one run.

MAME draws the whole picture at once at the end of the frame, the board draws it
line by line. When the program changes the screen meanwhile, the board shows part
of the old and part of the new picture. Such frames are counted as "mid-picture":
every pixel is the one of this MAME frame or of the one before or after.
Dots for which MAME has no rule and shows noise are left out and counted."""
import sys, wave, gzip
import numpy as np
A, B = sys.argv[1:3]; W, H = 512, 224; EV = int(next((a[6:] for a in sys.argv if a.startswith('every=')), 1))
PARTS = (('foreground', 0, 0x8000), ('background', 0x8000, 0x10000), ('colour', 0x10000, 0x12800), ('sprite', 0x12800, 0x13800), ('work', 0x13800, 0x17800)); R = 0x17800
class Pics:                       # pictures as 12 bit numbers, read one after the other
    def __init__(s, p, mame): s.p = p; s.m = mame; s.idx = np.loadtxt(p + '.idx', int, ndmin=1); s.rewind()
    def rewind(s): s.f = gzip.open(s.p + '.raw.gz'); s.n = -1; s.c = {}
    def next(s):
        z = W * H * (4 if s.m else 2); d = s.f.read(z)
        if len(d) < z: return None
        s.n += 1
        if not s.m: return np.frombuffer(d, '<u2').reshape(H, W)
        x = np.frombuffer(d, '<u4').reshape(H, W)
        return (x >> 12 & 0xF00 | x >> 8 & 0xF0 | x >> 4 & 0xF).astype(np.uint16)
    def get(s, k):
        while s.n < k: v = s.next(); s.c[s.n] = v
        for q in [q for q in s.c if q < k - 6]: del s.c[q]
        return s.c[k]
a, b = Pics(A, 0), Pics(B, 1)
def hashes(p):
    o = []
    while (x := p.next()) is not None: o.append(hash(x.tobytes()))
    p.rewind(); return o
ha, hb = hashes(a), hashes(b); ia, ib = a.idx, b.idx; n = min(len(ia), len(ib))
def equal(d): return sum(ha[ia[i]] == hb[ib[i + d]] for i in range(max(1, -d), min(n, len(ib) - d)))
off = max(range(-4, 5), key=lambda d: (equal(d), -abs(d)))
idx = [i for i in range(1, len(ia)) if 1 <= i + off < len(ib)]
pick = {idx[len(idx) * k // 6] for k in range(1, 6)}; show = []
eq = mid = odd = oddf = 0; rest = []; mids = []
for i in idx:
    j = i + off
    if i in pick: show.append((a.get(ia[i]).copy(), b.get(ib[j]).copy()))
    if ha[ia[i]] == hb[ib[j]]: eq += 1; continue
    lo = max(j - 1, 0); m0 = b.get(ib[lo]); y = b.get(ib[j]); m1 = b.get(ib[min(j + 1, len(ib) - 1)]); x = a.get(ia[i])
    k = x >= 0x8000; x = x & 0xFFF
    if k.any(): oddf += 1; odd += int(k.sum())
    if not ((x != y) & ~k).any(): eq += 1; continue
    c = int(((x != y) & (x != m0) & (x != m1) & ~k).sum())
    if c:
        rest.append((i, c))
        if len(rest) == 1: show.append((x.copy(), y.copy()))
    else: mid += 1; mids.append((i, int(((x != y) & ~k).sum())))
print(f'  pictures: {len(idx)} frames, offset {off}, distinct {len(ha)}/{len(hb)}, equal {eq}, mid-picture {mid} {mids[:5]}, other {len(rest)} {rest[:8]}; dots MAME has no rule for {odd} in {oddf} frames')
def ram(p):
    x = np.frombuffer(gzip.open(p + '.ram.gz').read(), np.uint8); return x[:len(x) // R * R].reshape(-1, R)
ma, mb = ram(A), ram(B); k = min(len(ma), len(mb))
for name, u, v in PARTS:
    q = ma[1:k, u:v] != mb[1:k, u:v]; d = np.nonzero(q.any(1))[0]; w = np.nonzero(q.any(0))[0]
    print(f'  {name} memory: {k - 1 - len(d)} of {k - 1} equal' + (f', first {[(int(i + 1) * EV, int(q[i].sum())) for i in d[:3]]} at ' + ' '.join(f'{z:04x}' for z in w[:10]) + (' ...' if len(w) > 10 else '') if len(d) else ''))
q = ma[1:k, 0x13800:0x17800] != mb[1:k, 0x13800:0x17800]; w = q.sum(0)
print('  work memory without the stack (3c00-3fff): %d of %d equal; bytes that ever differ (frames): ' % ((~q[:, :0x3C00].any(1)).sum(), k - 1) + (' '.join(f'{z:04x}({w[z]})' for z in np.nonzero(w[:0x3C00])[0][:60]) or 'none') + '; lowest stack byte that differs: ' + (hex(0x3C00 + int(np.nonzero(w[0x3C00:])[0][0])) if w[0x3C00:].any() else 'none'))
def writes(p, kind):
    r = [l.split() for l in open(p + '.log')]; return [(int(t[0]), t[2] + ':' + t[3]) for t in r if len(t) == 4 and t[1] == kind]
def clean(w): return [(t, x) for t, x in w if x[:5] not in ('90000', '90020', '90030')]    # their value is whatever was in a register
for q in ('main', 'oki', 'ym'):
    x, y = writes(A, q), writes(B, q)
    if q == 'main': x, y = clean(x), clean(y)
    m = min(len(x), len(y)); s = next((i for i in range(m) if x[i][1] != y[i][1]), m)
    dt = [(x[i][0] - y[i][0]) / 45312 for i in range(s)]
    print(f'  {q} writes: first {s} of {m} equal, time difference {min(dt, default=0):.3f} to {max(dt, default=0):.3f} ms' + (f', then {[z[1] for z in x[s:s+4]]} for {[z[1] for z in y[s:s+4]]} in frame {x[s][0] // 754560}' if s < m else ''))
    if q == 'ym':
        # the two chips' orders: a command that comes within microseconds of the player's tick can be played one tick later
        u, v = [z[1] for z in x], [z[1] for z in y]; L = 4000; good = 0; far = 0
        import difflib
        for c in range(0, m, L):
            for o in difflib.SequenceMatcher(None, u[c:c + L], v[c:c + L], autojunk=False).get_matching_blocks():
                good += o.size; far = max([far] + [abs(x[c + o.a + i][0] - y[c + o.b + i][0]) / 45312 for i in range(o.size)])
        print(f'  ym writes: in order {good} of {m}, those at most {far:.2f} ms apart')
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
    f = lambda q: np.rot90(np.stack([(q >> 8 & 15) * 17, (q >> 4 & 15) * 17, (q & 15) * 17], -1).astype(np.uint8), -1)
    Image.fromarray(np.vstack([np.hstack([f(s[k]) for s in show]) for k in (0, 1)])).save(sys.argv[-1])
