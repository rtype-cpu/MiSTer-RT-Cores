#!/usr/bin/env python3
"""compare.py <tb prefix> <mame prefix> [flip] [picture.png] : saved numbers of one run.

MAME draws the whole picture at once at the end of the frame, the board draws it
line by line. When the program changes the screen meanwhile, the board shows part
of the old and part of the new picture. Such frames are counted as "mid-picture":
every pixel is the one of this MAME frame or of the one before."""
import sys, wave
import numpy as np
A, B = sys.argv[1:3]; W, H = 256, 240
def load(p):
    raw = np.memmap(p + '.raw', '<u4', 'r').reshape(-1, H, W)
    return raw, np.loadtxt(p + '.idx', int, ndmin=1), np.fromfile(p + '.ram', np.uint8).reshape(-1, 4192)
(ra, ia, ma), (rb, ib, mb) = load(A), load(B)
mask = 0xffffff
hb = {}
for k in range(len(rb)): hb[k] = hash((rb[k] & mask).tobytes())
ha = {k: hash((ra[k] & mask).tobytes()) for k in range(len(ra))}
n = min(len(ia), len(ib))
def equal(d): return sum(ha[ia[i]] == hb[ib[i + d]] for i in range(max(0, -d), min(n, len(ib) - d)))
off = max(range(-4, 5), key=lambda d: (equal(d), -abs(d)))
idx = [i for i in range(1, len(ia)) if 1 <= i + off < len(ib)]
mid, rest = 0, []
for i in idx:
    if ha[ia[i]] == hb[ib[i + off]]: continue
    x, y, z = ra[ia[i]] & mask, rb[ib[i + off]] & mask, rb[ib[i + off - 1]] & mask
    c = int(((x != y) & (x != z)).sum())
    if c: rest.append((i, c))
    else: mid += 1
print(f'pictures: {len(idx)} frames, offset {off}, distinct {len(ra)}/{len(rb)}, equal {len(idx) - mid - len(rest)}, mid-picture {mid}, unexplained {len(rest)} {rest[:6]}')
names = [('tiles', 0x800, 0xc00), ('colours', 0xc00, 0x1000), ('sprites', 0x1000, 0x1060)]
for k, a, b in names:
    d = [(i, int((ma[i, a:b] != mb[i, a:b]).sum())) for i in idx]; d = [x for x in d if x[1]]
    print(f'  {k} memory: {len(idx) - len(d)} of {len(idx)} equal {d[:4]}')
d = ma[:, :0x7c0] != mb[:len(ma), :0x7c0] if len(ma) <= len(mb) else ma[:len(mb), :0x7c0] != mb[:, :0x7c0]
q = [0x8000 + k for k, c in enumerate(d.sum(0)) if c]; o = [k for k in q if not 0x82f0 <= k < 0x833d]
print(f'  work memory outside the stack: {int((~np.delete(d, range(0x2f0, 0x33d), 1).any(1)).sum())} of {len(d)} equal, differs at', ' '.join(f'{k:04x}' for k in o[:12]), '...' if len(o) > 12 else '')
# Pixels that are neither the old nor the new picture: the program clears a tile and then
# fills it, or writes the tile and its colour at different times. Such a pixel must be the
# one of (old, new or empty tile) with (old or new colour).
R = np.fromfile('roms/rom.bin', np.uint8); PAL = R[0xA000:0xA020]; lv = lambda b, w: sum(((b >> k) & 1) * v for k, v in enumerate(w))
RGB = [int(lv(c & 7, (0x21, 0x47, 0x97))) << 16 | int(lv(c >> 3 & 7, (0x21, 0x47, 0x97))) << 8 | int(lv(c >> 6, (0x47, 0x97))) for c in PAL.astype(int)]
def possible(i, y, x):
    flip = FLIP; hx, vy = (255 - x, 255 - y) if flip else (x, y); ty = (vy + int(ma[i, 0x1040 + hx // 8])) & 255; k = ty // 8 * 32 + hx // 8
    for c in {int(ma[i - 1, 0x800 + k]), int(ma[i, 0x800 + k]), 0x10}:
        px = (R[0x8000 + c * 8 + ty % 8] >> (7 - hx % 8) & 1) * 2 + (R[0x8800 + c * 8 + ty % 8] >> (7 - hx % 8) & 1)
        for t in {int(ma[i - 1, 0xc00 + k]), int(ma[i, 0xc00 + k])}: yield RGB[int(f'{t & 7:03b}'[::-1], 2) * 4 + int(px)]
FLIP = 'flip' in sys.argv[3:]
bad = []
for i, c in rest:
    x, y, z = ra[ia[i]] & mask, rb[ib[i + off]] & mask, rb[ib[i + off - 1]] & mask
    n = sum(int(x[q, w]) not in possible(i, int(q) + 8, int(w)) for q, w in zip(*np.nonzero((x != y) & (x != z))))
    if n: bad.append((i, n))
print(f'  of the {len(rest)} pictures left, {len(rest) - len(bad)} are tiles that were just being written, {len(bad)} have another reason (frame, pixels) {bad[:8]}')
def writes(p, kind):
    r = [l.split() for l in open(p + '.log')]; return [(int(t[0]), t[2] + t[3]) for t in r if t[1] == kind]
for k in ('reg', 'ay'):
    a, b = writes(A, k), writes(B, k); m = min(len(a), len(b)); s = next((i for i in range(m) if a[i][1] != b[i][1]), m)
    dt = [(a[i][0] - b[i][0]) / 18432 for i in range(s)]
    print(f'  {k} writes: first {s} of {m} equal, time difference {min(dt, default=0):.3f} to {max(dt, default=0):.3f} ms')
try:
    w = wave.open(B + '.wav'); y = np.frombuffer(w.readframes(w.getnframes()), '<i2').reshape(-1, w.getnchannels())[:, 0].astype(float)
    x = np.fromfile(A + '.s16', '<i2').astype(float); m = min(len(x), len(y)); AC = lambda v: v - np.convolve(np.pad(v, (480, 480), 'edge'), np.ones(961) / 961, 'valid')
    x, y = AC(x[:m]), AC(y[:m])
    if y.std() < 1: print(f'  sound: silent, tb {x.std():.1f} mame {y.std():.1f}')
    else:
        N = 1 << (2 * m - 1).bit_length(); c = np.fft.irfft(np.fft.rfft(y, N) * np.conj(np.fft.rfft(x, N)), N); c = np.concatenate([c[-4800:], c[:4800]]); o = int(np.argmax(c)) - 4800
        u, v = (x[:m - o], y[o:]) if o >= 0 else (x[-o:], y[:m + o])
        def sp(q):
            q = np.pad(q, (0, -len(q) % 4096)).reshape(-1, 4096) * np.hanning(4096); return np.abs(np.fft.rfft(q))[:, 2:1024]
        cr = lambda a, b: (a * b).sum() / np.sqrt((a * a).sum() * (b * b).sum())
        print(f'  sound: offset {o}, waveform {cr(u, v):.4f}, spectrum {cr(sp(u), sp(v)):.4f}, level mame/tb {v.std() / u.std():.3f}')
except FileNotFoundError: pass
a = np.concatenate([mb[:, 0xc00:0x1000].max(0)]); s = mb[:, 0x1000:0x1040].reshape(-1, 16, 4)
print(f'  highest colour bits: tiles {np.bitwise_or.reduce(mb[:, 0xc00:0x1000], None):02x}, sprites {np.bitwise_or.reduce(s[:, :, 2], None):02x}; sprites past column 240: {int(((s[:, :, 3] > 240) & (s[:, :, 1] != 0)).sum())}')
if sys.argv[-1].endswith('.png'):
    from PIL import Image
    pick = [idx[len(idx) * k // 6] for k in range(1, 6)] + [i for i, _ in rest[:1]]
    f = lambda q: np.rot90(np.stack([q >> 16 & 255, q >> 8 & 255, q & 255], -1).astype(np.uint8), -1)
    Image.fromarray(np.vstack([np.hstack([f(ra[ia[i]]) for i in pick]), np.hstack([f(rb[ib[i + off]]) for i in pick])])).save(sys.argv[-1])
