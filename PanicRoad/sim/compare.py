#!/usr/bin/env python3
"""compare.py <tb prefix> <mame prefix> [picture.png] : the core built with the rules of MAME against MAME.
Both draw the whole picture from the memory at the start of the blanking, so pictures must be equal."""
import sys, wave
import numpy as np
A, B = sys.argv[1:3]; W, H, R = 256, 224, 0x5000
def part(f, t, *sh):      # also while the simulation is still running
    a = np.memmap(f, t, 'r'); n = int(np.prod(sh)); return a[:len(a) // n * n].reshape(-1, *sh)
def load(p):
    r, m = part(p + '.raw', '<u4', H, W), part(p + '.ram', np.uint8, R); i = np.array([int(l) for l in open(p + '.idx').read().split('\n')[:-1]])
    return r, i[:min(len(m), int((i < len(r)).sum()))], m
(ra, ia, ma), (rb, ib, mb) = load(A), load(B)
M = 0xffffff
ha = [hash((q & M).tobytes()) for q in ra]; hb = [hash((q & M).tobytes()) for q in rb]
n = min(len(ia), len(ib))
def equal(d): return sum(ha[ia[i]] == hb[ib[i + d]] for i in range(max(0, -d), min(n, n - d)))
off = max(range(-3, 4), key=lambda d: (equal(d), -abs(d)))
idx = [i for i in range(2, n) if 0 <= i + off < n]
bad = [(i, int(((ra[ia[i]] ^ rb[ib[i + off]]) & M != 0).sum())) for i in idx if ha[ia[i]] != hb[ib[i + off]]]
print(f'pictures: {len(idx)} frames, offset {off}, distinct {len(ra)}/{len(rb)}, equal {len(idx) - len(bad)}, different {len(bad)} {bad[:8]}')
for k, a, b in (('work', 0, 0x2000), ('sprites', 0x2000, 0x4000), ('text', 0x4000, 0x5000)):
    d = (ma[:n, a:b] != mb[:n, a:b]); f = np.flatnonzero(d.any(1)); w = np.flatnonzero(d.any(0))
    base = {'sprites': 0x2000, 'text': 0xc000}.get(k, 0)
    print(f'  {k} memory: {n - len(f)} of {n} equal, first differences in frames {f[:6].tolist()}, at', ' '.join(f'{base + int(x):04x}' for x in w[:10]), f'({len(w)} places)' if len(w) else '')
def writes(p):
    r = {}
    for l in open(p + '.log'):
        if l.count(' ') != 3 or l[-1] != '\n': break
        t, k, a, d = l.split()
        if k != 'frame': r.setdefault(k, []).append((int(t), a + d))
    return r
def pairs(w):      # register and value; the sound program waits in a loop that writes 0f to register 14
    r, reg = [], None
    for t, x in w:
        if x[:4] == '0000': reg = x[4:]
        elif (reg, x[4:]) != ('14', '0f'): r.append((t, reg + x[4:]))
    return r
wa, wb = writes(A), writes(B)
for w in (wa, wb): w['ym'] = pairs(w.get('ym', []))
for k in ('reg', 'cmd', 'shm', 'shs', 'ym'):
    a, b = wa.get(k, []), wb.get(k, []); m = min(len(a), len(b)); s = next((i for i in range(m) if a[i][1] != b[i][1]), m)
    dt = [(a[i][0] - b[i][0]) / 8000 for i in range(s)]
    print(f'  {k} writes: first {s} of {len(a)}/{len(b)} equal, {sum(x[1] != y[1] for x, y in zip(a, b))} in another order, same writes {sorted(x[1] for x in a) == sorted(y[1] for y in b)}, time difference {min(dt, default=0):.4f} to {max(dt, default=0):.4f} ms')
a, b = [x[1] for x in wa['ym']], [x[1] for x in wb['ym']]
import difflib
ops = [(i, j - i, k, l - k) for o, i, j, k, l in difflib.SequenceMatcher(None, a[:20000], b[:min(20000, len(a) + 50)], autojunk=False).get_opcodes() if o != 'equal']
print(f'  ym as a list: {len(ops)} places differ (place and number core, place and number mame) {ops[:8]}')
try:
    w = wave.open(B + '.wav'); y = np.frombuffer(w.readframes(w.getnframes()), '<i2').reshape(-1, w.getnchannels())[:, 0].astype(float)
    x = np.fromfile(A + '.s16', '<i2').astype(float); m = min(len(x), len(y)); x, y = x[:m] - x[:m].mean(), y[:m] - y[:m].mean()
    if y.std() < 1: print(f'  sound: silent, core {x.std():.1f} mame {y.std():.1f}')
    else:
        N = 1 << (2 * m - 1).bit_length(); c = np.fft.irfft(np.fft.rfft(y, N) * np.conj(np.fft.rfft(x, N)), N); c = np.concatenate([c[-4800:], c[:4800]]); o = int(np.argmax(c)) - 4800
        u, v = (x[:m - o], y[o:]) if o >= 0 else (x[-o:], y[:m + o])
        def sp(q):
            q = np.pad(q, (0, -len(q) % 4096)).reshape(-1, 4096) * np.hanning(4096); return np.abs(np.fft.rfft(q))[:, 2:1024]
        cr = lambda a, b: (a * b).sum() / np.sqrt((a * a).sum() * (b * b).sum())
        print(f'  sound: offset {o}, waveform {cr(u, v):.4f}, spectrum {cr(sp(u), sp(v)):.4f}, level mame/core {v.std() / u.std():.3f}, highest core {np.abs(x).max():.0f}')
except FileNotFoundError: pass
from PIL import Image
pick = [idx[len(idx) * k // 7] for k in range(1, 6)] + [i for i, _ in bad[:2]]
f = lambda q: np.rot90(np.stack([q >> 16 & 255, q >> 8 & 255, q & 255], -1).astype(np.uint8), 1)
Image.fromarray(np.vstack([np.hstack([f(ra[ia[i]]) for i in pick]), np.hstack([f(rb[ib[i + off]]) for i in pick])])).save(A.rsplit('/', 1)[0] + '/pic.png')
