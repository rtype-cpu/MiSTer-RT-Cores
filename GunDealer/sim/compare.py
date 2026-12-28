#!/usr/bin/env python3
"""compare.py <tb prefix> <mame prefix> <picture.png> [pics=<prefix of the pictures>] [mid] : saved numbers of one run.

Colours: MAME 0.276 only uses 4 bits of each colour, the core 5. The four are compared here.
mid: the pictures come from the running core. MAME draws the whole picture at once at the start of the
blanking, the board line by line, so a frame can show part of the old and part of the new picture
("mid-picture": every pixel is the one of this MAME frame or of the one before)."""
import sys, wave, os
import numpy as np
A, B, PNG = sys.argv[1:4]; O = dict((x.split('=') + [''])[:2] for x in sys.argv[4:]); V = O.get('pics', A); W, H, RAM = 256, 224, 0x3c00
ma, mb = (np.memmap(p + '.ram', np.uint8, 'r').reshape(-1, RAM) for p in (A, B))
S = 0x3b80                                                   # the stack holds the place where the waiting loop was interrupted
m = min(len(ma), len(mb)) - 3
def same(d): return sum(np.array_equal(ma[i][:S], mb[i + d][:S]) for i in range(3, min(m, 900)))
off = max(range(-2, 3), key=lambda d: (same(d), -abs(d)))
bad = np.zeros(RAM, bool); R = {'palette': (0, 0x400), 'background': (0x400, 0xc00), 'foreground': (0xc00, 0x1c00), 'work memory': (0x1c00, S)}; badf = {k: [] for k in R}
n = 0
for i in range(max(0, -off), min(len(ma), len(mb) - off)):
    n += 1; d = ma[i] != mb[i + off]
    if d[:S].any():
        bad |= d
        for k, (a, b) in R.items():
            if d[a:b].any(): badf[k].append(i)
print(f'memory: {n} frames, offset {off}: ' + ', '.join(f'{k} {n - len(v)} equal' for k, v in badf.items()))
for k, v in badf.items():
    a, b = R[k]
    if v: print(f'  {k}: first at frame {v[0]}, differs at ' + ' '.join(f'{x + 0xc400:04x}' for x in (np.nonzero(bad[a:b])[0] + a)[:20]))
def writes(p, kind):
    f = 0; q = []
    for l in open(p + '.log'):
        t = l.split()
        if t[1] == 'frame': f = int(t[0])
        elif t[1] == kind: q.append((int(t[0]) - f, t[2] + t[3]))
    return q
for k in ('reg', 'ym'):
    a, b = writes(A, k), writes(B, k); c = min(len(a), len(b)); s = next((i for i in range(c) if a[i][1] != b[i][1]), c)
    dt = [a[i][0] - b[i][0] for i in range(s)]
    print(f'  {k} writes: first {s} of {len(a)}/{len(b)} equal, time in the frame differs by {min(dt, default=0)} to {max(dt, default=0)} processor clocks')
if os.path.getsize(V + '.raw'):
    ra, rb = (np.memmap(p + '.raw', '<u4', 'r').reshape(-1, H, W) for p in (V, B)); ia, ib = (np.loadtxt(p + '.idx', int, ndmin=1) for p in (V, B))
    q = lambda r, k: (r[k] >> 4) & 0x0f0f0f
    # the picture that MAME hands out at the end of a frame can be the one of the frame before
    chg = [i for i in range(3, min(len(ia), len(ib)) - 3) if ia[i] != ia[i - 1] and ia[i] >= 0][:150]
    good = lambda d: sum(np.array_equal(q(ra, ia[i]), q(rb, ib[i + d])) for i in chg)
    o = max(range(-2, 4), key=lambda d: (good(d), -abs(d))); idx = [i for i in range(1, len(ia)) if 1 <= i + o < len(ib) and ia[i] >= 0]; memo = {}
    # MAME puts the colours in when it hands out the picture, so they can be those of the next frame. Then the picture drawn
    # in Python from the memory is the one of the core, and with the later colours it is the one of MAME
    if 'rom' in O:
        from render import Render, registers
        draw, regs = Render(O['rom'], 'second' in O), registers(B + '.log')
    def later(i, k): return np.array_equal(draw(mb[i], regs[i]), rab(i)) and np.array_equal(draw(mb[i], regs[i], mb[i + 1]) >> 4 & 0x0f0f0f, q(rb, k[1]))
    rab = lambda i: ra[ia[i]]
    eq = mid = next_ = 0; rest = []
    for i in idx:
        k = (ia[i], ib[i + o], ib[i + o - 1])
        if k not in memo:
            x, y = q(ra, k[0]), q(rb, k[1]); z = q(rb, k[2]); memo[k] = 0 if np.array_equal(x, y) else (int(((x != y) & (x != z)).sum()) if 'mid' in O else int((x != y).sum())) or -1
        c = memo[k]
        if c == 0: eq += 1
        elif c < 0: mid += 1
        elif 'rom' in O and 'mid' not in O and o == 1 and i + 1 < len(mb) and later(i, k): next_ += 1
        else: rest.append((i, c))
    print(f'pictures: {len(idx)} frames, offset {o}, distinct {len(ra)}/{len(rb)}, equal {eq}, mid-picture {mid}, with the colours of one frame later in MAME {next_}, other {len(rest)} {rest[:6]}')
    from PIL import Image
    pick = [idx[len(idx) * k // 7] for k in range(1, 7)] + [i for i, _ in rest[:1]]
    f = lambda p: np.rot90(np.stack([p >> 16 & 255, p >> 8 & 255, p & 255], -1).astype(np.uint8), 1)
    Image.fromarray(np.vstack([np.hstack([f(ra[ia[i]]) for i in pick]), np.hstack([f(rb[ib[i + o]]) for i in pick])])).save(PNG)
if os.path.exists(B + '.wav') and 'nosound' not in O:
    w = wave.open(B + '.wav'); y = np.frombuffer(w.readframes(w.getnframes()), '<i2').reshape(-1, w.getnchannels())[:, 0].astype(float)
    x = np.fromfile(A + '.s16', '<i2').astype(float); c = min(len(x), len(y), 48000 * 90)
    AC = lambda v: v - np.convolve(np.pad(v, (480, 480), 'edge'), np.ones(961) / 961, 'valid')
    x, y = AC(x[:c]), AC(y[:c])
    if y.std() < 1: print(f'sound: silent, tb {x.std():.1f} mame {y.std():.1f}')
    else:
        N = 1 << (2 * c - 1).bit_length(); r = np.fft.irfft(np.fft.rfft(y, N) * np.conj(np.fft.rfft(x, N)), N); r = np.concatenate([r[-4800:], r[:4800]]); o = int(np.argmax(r)) - 4800
        u, v = (x[:c - o], y[o:]) if o >= 0 else (x[-o:], y[:c + o])
        def sp(q):
            q = np.pad(q, (0, -len(q) % 4096)).reshape(-1, 4096) * np.hanning(4096); return np.abs(np.fft.rfft(q))[:, 2:1700]
        cr = lambda a, b: (a * b).sum() / np.sqrt((a * a).sum() * (b * b).sum())
        print(f'sound: offset {o} samples, waveform {cr(u, v):.4f}, spectrum {cr(sp(u), sp(v)):.4f}, level mame/tb {v.std() / u.std():.3f}')
