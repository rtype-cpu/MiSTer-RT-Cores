#!/usr/bin/env python3
"""compare.py <tb prefix> <mame prefix> [picture.png] : saved numbers of one run.
Pictures are lined up by the frame offset with the most equal ones; writes are compared in order."""
import sys, zlib, wave
import numpy as np
A, B = sys.argv[1:3]; W, H = 512, 236
def idx(p): return [(l.split()[0], int(l.split()[1])) for l in open(p + '.idx')]
def pic(p, at): f = open(p + '.pic', 'rb'); f.seek(at); return np.frombuffer(zlib.decompressobj().decompress(f.read(W * H * 2 + 9999)), '<u2').reshape(H, W)
ia, ib = idx(A), idx(B)
def eq(d): return sum(ia[i][0] == ib[i + d][0] for i in range(max(0, -d), min(len(ia), len(ib) - d)) if i > 30)
def change(l): return [i for i in range(1, len(l)) if l[i][0] != l[i - 1][0]]
off = max(range(-12, 13), key=lambda d: (eq(d), -abs(d)))
ids = [i for i in range(len(ia)) if 0 <= i + off < len(ib)]
bad = [i for i in ids if ia[i][0] != ib[i + off][0]]
late = [i for i in bad if i + off > 0 and ia[i][0] == ib[i + off - 1][0]]; early = [i for i in bad if i + off + 1 < len(ib) and ia[i][0] == ib[i + off + 1][0]]
rest = [i for i in bad if i not in set(late) | set(early)]
gone = [(i, int((pic(A, ia[i][1]) != pic(B, ib[i + off][1])).sum())) for i in rest[:6]]
print(f'pictures: {len(ids)} frames, offset {off}, {len(set(x[0] for x in ia))} different ones, equal {len(ids) - len(bad)}, one frame late {len(late)} {late[:6]}, one frame early {len(early)} {early[:6]}, different {len(rest)} (frame, dots) {gone}')
da, db = ([y - x for x, y in zip(c, c[1:])] for c in (change(ia), change(ib)))
print('  frames from new picture to new picture: tb', {k: da.count(k) for k in sorted(set(da))[:9]}, 'mame', {k: db.count(k) for k in sorted(set(db))[:9]})
def log(p): return [l.split() for l in open(p + '.log')]
la, lb = log(A), log(B)
for k in ('blit', 'oki1', 'oki2', 'oki3', 'ctl'):
    a, b = ([(float(t[0]), t[2:]) for t in l if t[1] == k] for l in (la, lb))
    m = min(len(a), len(b)); s = next((i for i in range(m) if a[i][1] != b[i][1]), m); dt = [a[i][0] - b[i][0] for i in range(s)]
    line = f'  {k} writes: first {s} of {len(a)}/{len(b)} equal'
    if dt: line += f', time difference {min(dt):.2f} to {max(dt):.2f} ms'
    if s < m: line += f'; then {a[s]} / {b[s]}'
    print(line)
try:
    w = wave.open(B + '.wav'); y = np.frombuffer(w.readframes(w.getnframes()), '<i2').reshape(-1, w.getnchannels())[:, 0].astype(float)
    x = np.fromfile(A + '.s16', '<i2').astype(float); m = min(len(x), len(y)); x, y = x[:m], y[:m]
    if x.std() < 1 or y.std() < 1: print(f'  sound: silent, tb {x.std():.1f} mame {y.std():.1f}')
    else:
        F = 1 << (2 * m - 1).bit_length(); c = np.fft.irfft(np.fft.rfft(y, F) * np.conj(np.fft.rfft(x, F)), F); c = np.concatenate([c[-4800:], c[:4800]]); o = int(np.argmax(c)) - 4800
        u, v = (x[:m - o], y[o:]) if o >= 0 else (x[-o:], y[:m + o])
        def sp(q): q = np.pad(q, (0, -len(q) % 4096)).reshape(-1, 4096) * np.hanning(4096); return np.abs(np.fft.rfft(q))[:, 2:1024]
        cr = lambda a, b: (a * b).sum() / np.sqrt((a * a).sum() * (b * b).sum())
        print(f'  sound: offset {o / 48:.2f} ms, waveform {cr(u, v):.4f}, spectrum {cr(sp(u), sp(v)):.4f}, level mame/tb {v.std() / u.std():.3f}, highest {int(abs(x).max())}/{int(abs(y).max())}')
except FileNotFoundError: pass
if len(sys.argv) > 3 and len(ids) > 9:
    from PIL import Image
    pick = [ids[len(ids) * k // 9] for k in range(1, 9) if ids] + rest[:2]
    f = lambda q: np.rot90(np.stack([(q >> 10 & 31) << 3, (q >> 5 & 31) << 3, (q & 31) << 3], -1).astype(np.uint8), -1)
    Image.fromarray(np.vstack([np.hstack([f(pic(A, ia[i][1])) for i in pick]), np.hstack([f(pic(B, ib[i + off][1])) for i in pick])])).resize((236 * len(pick) // 2, 512)).save(sys.argv[3])
