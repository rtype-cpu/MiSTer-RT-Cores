#!/usr/bin/env python3
"""compare.py <tb prefix> <mame prefix> [picture.png] [turned] : saved numbers of one run.

MAME draws the whole picture at
the end of the frame, the board line by line. When the program changes the
screen meanwhile, the board shows part of the old and part of the new picture.
Such frames are "mid-picture": every pixel is the one of this MAME frame or of
the one before."""
import sys, wave
import numpy as np
A, B = sys.argv[1:3]; W, H = 320, 224; N = 0xC000 + 0x200 + 0x2000; mask = 0xffffff
raw = lambda p: np.memmap(p + '.raw', '<u4', 'r').reshape(-1, H, W)
idx = lambda p: np.loadtxt(p + '.idx', int, ndmin=1)
ram = lambda p: np.fromfile(p + '.ram', np.uint8).reshape(-1, N)
ra, ia, ma, rb, ib, mb = raw(A), idx(A), ram(A), raw(B), idx(B), ram(B)
ga = lambda i: ra[ia[i]] & mask
gb = lambda i: rb[ib[i]] & mask
ha = [hash((r & mask).tobytes()) for r in ra]; hb = [hash((r & mask).tobytes()) for r in rb]
n = min(len(ia), len(ib))
off = 1    # MAME hands out each picture one frame later
# until the program sets the first colours MAME shows white
sk = next((i for i in range(1, len(ib)) if ib[i] >= 2), 1)
ids = [i for i in range(max(1, sk), len(ia)) if 1 <= i + off < len(ib)]
mid, rest = 0, []
for i in ids:
    if ha[ia[i]] == hb[ib[i + off]]: continue
    x, y, z = ga(i), gb(i + off), gb(i + off - 1); c = int(((x != y) & (x != z)).sum())
    if c: rest.append((i, c))
    else: mid += 1
print(f'pictures: {len(ids)} frames, offset {off}, distinct {len(ra)}/{len(rb)}, equal {len(ids) - mid - len(rest)}, mid-picture {mid}, unexplained {len(rest)} {rest[:8]}')
for k, a, b in (('pattern', 0, 0x4000), ('tile', 0x4000, 0x7000), ('sprite and scroll', 0x7000, 0x7400), ('colour', 0xC000, 0xC200), ('work', 0xC200, 0xD200), ('stack', 0xD200, 0xD28C), ('more work', 0xD28C, 0xE200)):
    d = [(i, int((ma[i, a:b] != mb[i, a:b]).sum())) for i in ids if i < len(ma) and i < len(mb)]; e = [x for x in d if x[1]]
    print(f'  {k} memory: {len(d) - len(e)} of {len(d)} equal {e[:5]}')
    if e: c = (ma[[i for i in ids if i < len(ma) and i < len(mb)], a:b] != mb[[i for i in ids if i < len(ma) and i < len(mb)], a:b]).sum(0); o = np.argsort(-c)[:14]; base = -0xC000 if k == 'colour' else 0x4000 if a < 0xC000 else 0x8000 - 0xC200; print('    most often:', ' '.join(f'{a + base + q:04x}:{c[q]}' for q in o if c[q]))
rd = lambda p: [l.split() for l in open(p + '.log')]
la, lb = rd(A), rd(B)
sel = lambda l, k: [(int(t[0]), t[2] + t[3]) for t in l if t[1] == k]
for k in ('reg', 'snd'):
    a, b = sel(la, k), sel(lb, k); m = min(len(a), len(b)); s = next((i for i in range(m) if a[i][1] != b[i][1]), m)
    if s < m: print('    tb', *(f'{x[0]}:{x[1]}' for x in a[max(0, s - 3):s + 6])); print('    mame', *(f'{x[0]}:{x[1]}' for x in b[max(0, s - 3):s + 6]))
    dt = [(a[i][0] - b[i][0]) / 7000 for i in range(s)]
    print(f'  {k} writes: first {s} of {m} equal, time difference {min(dt, default=0):.3f} to {max(dt, default=0):.3f} ms')
for k in ('low', 'bitmap', 'ppi', 'vrg'):
    q = sorted({t[2] for t in lb if t[1] == k})
    if q: print(f'  MAME writes at {k}: {len(q)} addresses {q[0]}-{q[-1]}, values', sorted({t[3] for t in lb if t[1] == k})[:12])
def regs(l):
    d, r = {}, 0
    for _, v in sel(l, 'snd'):
        if v[:4] == 'a004': r = v[4:]
        else: d.setdefault(r, []).append(v[4:])
    return d
qa, qb = regs(la), regs(lb); bad = [r for r in sorted(set(qa) | set(qb)) if (lambda x, y: x[:min(len(x), len(y))] != y[:min(len(x), len(y))] or abs(len(x) - len(y)) > 3)(qa.get(r, []), qb.get(r, []))]
print(f'  sound registers: {len(set(qa) | set(qb))} used, same values in the same order in all but {len(bad)} {bad[:20]}, {sum(map(len, qa.values()))}/{sum(map(len, qb.values()))} writes')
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
if len(sys.argv) > 3:
    from PIL import Image
    pick = [ids[len(ids) * k // 9] for k in range(1, 9)] + [i for i, _ in rest[:2]]
    f = lambda q: np.stack([q >> 16 & 255, q >> 8 & 255, q & 255], -1).astype(np.uint8)
    Image.fromarray(np.vstack([np.hstack([np.rot90(f(ga(i))) for i in pick]), np.hstack([np.rot90(f(gb(i + off))) for i in pick])])).save(sys.argv[3])
