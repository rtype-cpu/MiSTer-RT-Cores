#!/usr/bin/env python3
"""compare.py <tb prefix> <mame prefix> [picture.png] [turned] : saved numbers of one run.

MAME's picture is the board's mirrored top to bottom (it shows it with x and y
exchanged, the board's monitor is just turned). MAME draws the whole picture at
the end of the frame, the board line by line. When the program changes the
screen meanwhile, the board shows part of the old and part of the new picture.
Such frames are "mid-picture": every pixel is the one of this MAME frame or of
the one before or after. "half turned": the same for the picture turned by 180 degrees
(cocktail table, Flip Screen option)."""
import sys, wave
import numpy as np
A, B = sys.argv[1:3]; W, H = 256, 224; N = 0x880 + 0x100 + 0x2000; mask = 0xffffff
raw = lambda p: np.memmap(p + '.raw', '<u4', 'r').reshape(-1, H, W)
# below: board raster = ga; MAME turned upside down = gb
idx = lambda p: np.loadtxt(p + '.idx', int, ndmin=1)
ram = lambda p: np.fromfile(p + '.ram', np.uint8).reshape(-1, N)
ra, ia, ma, rb, ib, mb = raw(A), idx(A), ram(A), raw(B), idx(B), ram(B)
ga = lambda i: ra[ia[i]] & mask
gb = lambda i: rb[ib[i]][::-1] & mask
ha = [hash((r & mask).tobytes()) for r in ra]; hb = [hash((r[::-1] & mask).tobytes()) for r in rb]
n = min(len(ia), len(ib))
eq = lambda d: sum(ha[ia[i]] == hb[ib[i + d]] for i in range(max(0, -d), min(n, len(ib) - d)))
off = 0 if eq(0) > 0.7 * max(map(eq, range(-4, 5))) else max(range(-4, 5), key=eq)
# until the program sets the first colours MAME shows white
sk = next((i for i in range(1, len(ib)) if ib[i] >= 2), 1)
ids = [i for i in range(max(1, sk), len(ia)) if 1 <= i + off < len(ib)]
mid, turned, rest = 0, 0, []
for i in ids:
    if ha[ia[i]] == hb[ib[i + off]]: continue
    x, y, z, o = ga(i), gb(i + off), gb(i + off - 1), gb(min(i + off + 1, len(ib) - 1)); c = int(((x != y) & (x != z) & (x != o)).sum())
    if not c: mid += 1; continue
    u = x[::-1, ::-1]; d = int(((u != y) & (u != z) & (u != o)).sum())
    if d: rest.append((i, min(c, d)))
    else: turned += 1
print(f'pictures: {len(ids)} frames, offset {off}, distinct {len(ra)}/{len(rb)}, equal {len(ids) - mid - turned - len(rest)}, mid-picture {mid}, half turned {turned}, unexplained {len(rest)} {rest[:8]}')
pw = [int(l.split()[3], 16) for l in open(B + '.log') if ' frame ' in l]
def still(i):
    j = i + off; return all((mb[k] == mb[k - 1])[0x80:0x960].all() and not pw[k] for k in (max(j - 1, 1), j, min(j + 1, len(mb) - 1)))
q = [r for r in rest if still(r[0])]
print(f'  of the unexplained ones, {len(rest) - len(q)} are while the program writes tiles, sprites or colours; {len(q)} on a still screen {q[:8]}')
for k, a, b in (('tiles', 0x80, 0x800), ('sprites and scroll', 0x880, 0x980), ('work', 0x980 + 0x880, 0x980 + 0x2000)):
    d = [(i, int((ma[i, a:b] != mb[i, a:b]).sum())) for i in ids if i < len(ma) and i < len(mb)]; e = [x for x in d if x[1]]
    print(f'  {k} memory: {len(d) - len(e)} of {len(d)} equal {e[:5]}')
rd = lambda p: [l.split() for l in open(p + '.log')]
la, lb = rd(A), rd(B)
sel = lambda l, k: [(int(t[0]), t[2] + t[3]) for t in l if t[1] == k and not (t[2][:2] in ('c8',) and t[2] in ('c800', 'c801')) and t[2] != 'ca00']
for k in ('reg', 'snd'):
    a, b = sel(la, k), sel(lb, k); m = min(len(a), len(b)); s = next((i for i in range(m) if a[i][1] != b[i][1]), m)
    dt = [(a[i][0] - b[i][0]) / 8000 for i in range(s)]
    print(f'  {k} writes: first {s} of {m} equal, time difference {min(dt, default=0):.3f} to {max(dt, default=0):.3f} ms')
for k in ('low', 'odd'):
    q = sorted({t[2] for t in lb if t[1] == k})
    if q: print(f'  MAME writes at {k}: {len(q)} addresses {q[0]}-{q[-1]}, values', sorted({t[3] for t in lb if t[1] == k})[:12])
try:
    w = wave.open(B + '.wav'); y = np.frombuffer(w.readframes(w.getnframes()), '<i2').reshape(-1, w.getnchannels())[:, 0].astype(float)
    x = np.fromfile(A + '.s16', '<i2').astype(float); m = min(len(x), len(y)); AC = lambda v: v - np.convolve(np.pad(v, (480, 480), 'edge'), np.ones(961) / 961, 'valid')
    print(f'  sound: highest value tb {int(abs(x).max())}, mame {int(abs(y).max())}')
    x, y = AC(x[:m]), AC(y[:m])
    if y.std() < 1 or x.std() < 1: print(f'  sound: silent, tb {x.std():.1f} mame {y.std():.1f}')
    else:
        F = 1 << (2 * m - 1).bit_length(); c = np.fft.irfft(np.fft.rfft(y, F) * np.conj(np.fft.rfft(x, F)), F); c = np.concatenate([c[-4800:], c[:4800]]); o = int(np.argmax(c)) - 4800
        u, v = (x[:m - o], y[o:]) if o >= 0 else (x[-o:], y[:m + o])
        def sp(q): q = np.pad(q, (0, -len(q) % 4096)).reshape(-1, 4096) * np.hanning(4096); return np.abs(np.fft.rfft(q))[:, 2:1024]
        cr = lambda a, b: (a * b).sum() / np.sqrt((a * a).sum() * (b * b).sum())
        print(f'  sound: offset {o}, waveform {cr(u, v):.4f}, spectrum {cr(sp(u), sp(v)):.4f}, level mame/tb {v.std() / u.std():.3f}')
except FileNotFoundError: pass
o = mb[:, 0x880:0x920].reshape(len(mb), -1); at = o[:, :128].reshape(-1, 32, 4); used = [at[f, l & 31] for f in range(0, len(mb), 7) for l in o[f, 128:160]]; used = np.array([u for u in used if 0 < u[0] < 230])
if len(used): print(f'  sprite attributes in use: OR {np.bitwise_or.reduce(used[:, 1]):02x} AND {np.bitwise_and.reduce(used[:, 1]):02x}; list bytes OR {np.bitwise_or.reduce(o[:, 128:160], None):02x}')
if len(sys.argv) > 3:
    from PIL import Image
    pick = [ids[len(ids) * k // 9] for k in range(1, 9)] + [i for i, _ in rest[:2]]
    f = lambda q: np.stack([q >> 16 & 255, q >> 8 & 255, q & 255], -1).astype(np.uint8)
    Image.fromarray(np.vstack([np.hstack([f(ga(i)) if 0 else np.rot90(f(ga(i)), -1) for i in pick]), np.hstack([np.rot90(f(gb(i + off)), -1) for i in pick])])).save(sys.argv[3])
