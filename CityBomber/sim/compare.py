#!/usr/bin/env python3
"""compare.py <tb prefix> <mame prefix> [every=n] [picture.png] : saved numbers of one run.

MAME draws tiles and sprites of the same moment, the board shows the sprites two
pictures later than the tiles. So the simulation compares its pictures with the
board's rules (see t.txt), and here the memories of both are compared, and the picture
that MAME's own rules make from the memories of the core with the picture of MAME."""
import sys, wave, gzip, ctypes, os
import numpy as np
A, B = sys.argv[1:3]; W, H = 256, 224; EV = int(next((a[6:] for a in sys.argv if a.startswith('every=')), 1)); CLK = 55296
PARTS = (('character', 0, 0x10000), ('tile', 0x10000, 0x14000), ('scroll', 0x14000, 0x15000), ('sprite', 0x15000, 0x16000), ('colour', 0x16000, 0x18000), ('work', 0x18000, 0x20000)); R = 0x20000
MASK = np.ones(R, bool); MASK[0x12000:0x18000:2] = False          # these memories are 8 bits wide
def ram(p):
    x = np.frombuffer(gzip.open(p + '.ram.gz').read(), np.uint8); return x[:len(x) // R * R].reshape(-1, R)
ma, mb = ram(A), ram(B)
def same(d): return sum((ma[i] == mb[i + d])[MASK].mean() for i in range(max(1, -d), min(len(ma), len(mb) - d)))
off = 0
if EV == 1: off = max((0, -1, 1, -2, 2), key=same)
k = [i for i in range(1, len(ma)) if 0 <= i + off < len(mb)]
print(f'  memories, every {EV} frames, offset {off}:')
for name, u, v in PARTS:
    w = MASK[u:v]; bad = []; at = np.zeros(int(w.sum()), bool)
    for i in k:
        q = (ma[i, u:v] != mb[i + off, u:v])[w]
        if q.any(): bad.append((i * EV, int(q.sum()))); at |= q
    ad = np.nonzero(w)[0][at]
    print(f'  {name}: {len(k) - len(bad)} of {len(k)} equal' + (f', first {bad[:3]}, most {max(b[1] for b in bad)}, at ' + ' '.join(f'{z:04x}' for z in ad[:10]) + (f' ... ({len(ad)})' if len(ad) > 10 else '') if bad else ''))
so = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'model.so')
L = ctypes.CDLL(so); P = lambda x: x.ctypes.data_as(ctypes.c_void_p)
def draw(m):
    m = np.ascontiguousarray(m); o = np.zeros(W * H, np.uint16); L.draw(P(m), P(m), P(m), 0, P(o)); return o
class Pics:
    def __init__(s, p, mame): s.f = gzip.open(p + '.raw.gz'); s.idx = np.loadtxt(p + '.idx', int, ndmin=1); s.n = -1; s.m = mame; s.v = None
    def get(s, i):                 # i only goes up
        while s.n < s.idx[i]: s.v = s.f.read(W * H * (4 if s.m else 2)); s.n += 1
        if not s.m: return np.frombuffer(s.v, '<u2')
        x = np.frombuffer(s.v, '<u4'); return ((x >> 19 & 31) | (x >> 11 & 31) << 5 | (x >> 3 & 31) << 10).astype(np.uint16)
b = Pics(B, 1); eq = 0; rest = []; show = []; pick = {k[len(k) * q // 6] for q in range(1, 6)}
# MAME hands out the picture of a frame one frame later and with the colours of that moment.
# The turning of the picture is in no memory: it comes from the writes to the control register.
ct = [(int(t[0]), int(t[3], 16)) for t in (l.split() for l in open(B + '.log')) if t[1] == 'ctrl']
if EV == 1:
    n = last = 0
    for i in k:
        j = i + off + 1
        while n < len(ct) and ct[n][0] <= j * 912384: last = ct[n][1]; n += 1
        if j >= len(b.idx) or i + 1 >= len(ma): break
        m = ma[i].copy(); m[0x16000:0x18000] = ma[i + 1, 0x16000:0x18000]; m[0x1800F] = last
        x, y = draw(m), b.get(j); d = int((x != y).sum())
        if d: rest.append((i, d))
        else: eq += 1
        if i in pick: show.append((i, x, y))
    print(f'  pictures with MAME\'s rules from the memories of the core: {eq} equal to MAME, {len(rest)} not {rest[:10]}')
def writes(p, kind): r = [l.split() for l in open(p + '.log')]; return [(int(t[0]), t[2] + ':' + t[3]) for t in r if len(t) == 4 and t[1] == kind]
for q in ('ctrl', 'latch', 'adc', 'bank', 'pcm', 'scc', 'ym'):
    x, y = writes(A, q), writes(B, q); m = min(len(x), len(y)); s = next((i for i in range(m) if x[i][1] != y[i][1]), m)
    dt = [(x[i][0] - y[i][0]) / CLK for i in range(s)]
    print(f'  {q} writes: first {s} of {m} equal, time difference {min(dt, default=0):.3f} to {max(dt, default=0):.3f} ms' + (f', then {[z[1] for z in x[s:s+4]]} for {[z[1] for z in y[s:s+4]]} in frame {x[s][0] // 912384}' if s < m else ''))
if os.path.exists(B + '.wav') and os.path.getsize(A + '.s16'):
    w = wave.open(B + '.wav'); y = np.frombuffer(w.readframes(w.getnframes()), '<i2').reshape(-1, w.getnchannels())[:, 0].astype(float)
    x = np.fromfile(A + '.s16', '<i2').astype(float); m = min(len(x), len(y)); x, y = x[:m], y[:m]
    def hp(v): c = np.cumsum(np.insert(np.pad(v, (480, 480), 'edge'), 0, 0)); return v - (c[961:] - c[:-961]) / 961
    print(f'  sound: core peak {int(x.min())} to {int(x.max())}, mame {int(y.min())} to {int(y.max())}')
    x, y = hp(x), hp(y)
    if y.std() < 1: print(f'  sound: silent, core {x.std():.1f} mame {y.std():.1f}')
    else:
        N = 1 << (2 * m - 1).bit_length(); c = np.fft.irfft(np.fft.rfft(y, N) * np.conj(np.fft.rfft(x, N)), N); c = np.concatenate([c[-4800:], c[:4800]]); o = int(np.argmax(c)) - 4800
        u, v = (x[:m - o], y[o:]) if o >= 0 else (x[-o:], y[:m + o])
        def sp(q): q = np.pad(q, (0, -len(q) % 4096)).reshape(-1, 4096) * np.hanning(4096); return np.abs(np.fft.rfft(q))[:, 2:1024]
        cr = lambda a, b: (a * b).sum() / np.sqrt((a * a).sum() * (b * b).sum())
        print(f'  sound: offset {o}, waveform {cr(u, v):.4f}, spectrum {cr(sp(u), sp(v)):.4f}, level mame/core {v.std() / max(u.std(), 1e-9):.3f}')
if show and sys.argv[-1].endswith('.png'):
    from PIL import Image
    a = Pics(A, 0); g = lambda q: np.rot90((np.stack([q & 31, q >> 5 & 31, q >> 10 & 31], -1).reshape(H, W, 3) * 8.226).astype(np.uint8), 1)
    rows = [np.hstack([g(a.get(i)) for i, _, _ in show])] if len(a.idx) else []
    rows.append(np.hstack([g(y) for _, _, y in show])); Image.fromarray(np.vstack(rows)).save(sys.argv[-1])
