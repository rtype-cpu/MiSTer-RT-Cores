#!/usr/bin/env python3
"""lines.py <tb prefix> <mame prefix> <rom.bin> <colours of MAME> : where does each unequal picture come from?
A drawing routine of its own, after MAME's dkong_v.cpp, draws from MAME's writes to the memory (OUT.pw).
1. MAME draws each line at the moment when the beam begins it. The routine must give every picture of MAME.
2. The core draws a line while the beam is in it, and its writes are up to 300 clocks of 3.072 MHz (1.5 lines) apart
   from MAME's. So each line that differs must be what the routine draws from MAME's memory within that time."""
import sys, os
from collections import Counter
import numpy as np
A, B, ROM, PAL = sys.argv[1:5]; W, H = 256, 224; TURN = os.getenv('TURN') == '1'; LINE = 192; LATE = 300
rom = np.fromfile(ROM, np.uint8); pal = np.array([int(x, 16) for x in open(PAL)], '<u4')
bit = lambda r: ((r[:, None] >> np.arange(7, -1, -1)) & 1).astype(np.uint8)
CH = (bit(rom[0x4800:0x5000]) << 1 | bit(rom[0x4000:0x4800])).reshape(256, 8, 8)
g = rom[0x5000:0x9000]; half = lambda p, h: bit(g[p * 0x2000 + h * 0x1000:][:0x1000]).reshape(256, 16, 8)
OB = np.concatenate([half(1, 0) << 1 | half(0, 0), half(1, 1) << 1 | half(0, 1)], 2)          # 256 objects of 16 x 16
COL = rom[0x9200:0x9300] & 15; X = np.arange(256)
def row(m, y):
    """line y (16-239) from the memory m (1000-1FFF)"""
    fl = m[0x582] & 1; bank = (m[0x586] & 1 | (m[0x587] & 1) << 1) << 6
    tx, ty = (X ^ 255, y ^ 255) if fl else (X, y); t = (ty >> 3) * 32 + (tx >> 3)
    o = bank | COL[(ty >> 5) * 32 + (tx >> 3)].astype(int) << 2 | CH[m[0x800 + t], ty & 7, tx & 7]
    s = m[(m[0x583] & 1) << 9:][:512].reshape(128, 4).astype(int)
    r = s[:, 0] + (0xF7 + 1 + ((y - 1 & 255) ^ 255) if fl else 0xF9 + 1 + (y - 1)) & 255
    for k in np.nonzero(r >= 0xF0)[0][:16]:
        _, c, a, x = s[k]; q = OB[(c & 127) + ((a & 16) << 3), (r[k] & 15) ^ (15 if c & 128 else 0)]
        x = (x + 0xF8) & 255; fx = bool(a & 128) ^ bool(fl)
        if fl: x = (x ^ 255) - 15
        if fx: q = q[::-1]
        d = (x + np.arange(16)) & 255; v = q > 0; o[d[v]] = bank | (a & 15) << 2 | q[v]
    return pal[o]
pw = np.fromfile(B + '.pw', np.dtype([('t', '<u4'), ('a', '<u2'), ('d', '<u2')])); T, AD, DA = pw['t'].astype(np.int64), pw['a'] & 0xfff, pw['d'].astype(np.uint8)
F = np.array([int(l.split()[0]) for l in open(B + '.log') if ' frame ' in l]); ia, ib = (np.loadtxt(p + '.idx', int, ndmin=1) for p in (A, B))
ra, rb = (np.memmap(p + '.raw', '<u4', 'r').reshape(-1, H, W) for p in (A, B))
if TURN: ra = ra[:, ::-1, ::-1]
m = np.zeros(4096, np.uint8); k = 0; own = [0, 0]; C = Counter(); rows = Counter(); bads = []; rest = []; far = Counter(); LAST = 0 if TURN else H - 1
def late(v, vy, at, want):                                                             # an instruction that has begun ends before MAME draws the line
    q = m.copy()
    for j in range(k, np.searchsorted(T, at + 48, 'right')):
        if q[AD[j]] == DA[j]: continue
        q[AD[j]] = DA[j]
        if np.array_equal(row(q, vy), want): return True
    return False
near = lambda i: rb[ib[max(0, min(i, len(ib) - 1))]] & 0xffffff
for i in range(1, min(len(ia), len(ib)) - 1):                                           # drawn from F[i-1] to F[i]: core picture i, MAME picture i+1
    x = pal[ra[ia[i]] >> 24]; x[LAST] = pal[ra[ia[i + 1]][LAST] >> 24]                  # the core shows its last line after the end of the frame
    y = near(i + 1); C['pictures'] += 1; good = True
    diff = (x != y).any(1); snap = {}
    for v in range(16, 240):
        at = F[i - 1] + (v + 24) * LINE; e = np.searchsorted(T, at, 'right'); m[AD[k:e]] = DA[k:e]; k = e
        sy = 255 - v - 16 if TURN else v - 16; vy = 255 - v if TURN else v              # place in the picture, line of the game's picture
        if ib[i + 1] != ib[i] or i < 3: good &= np.array_equal(row(m, vy), y[sy]) or late(v, vy, at, y[sy])
        if diff[sy]: snap[sy] = (m.copy(), e, at, vy)
    if ib[i + 1] != ib[i] or i < 3: own[0] += 1; own[1] += good
    if not diff.any(): C['equal'] += 1; continue
    three = [near(i + 1 + z) for z in (-1, 0, 1)]; whole = np.stack([(x == n).all(1) for n in three]).any(0).all(); kind = 'whole lines of neighbours' if whole else 'something else'
    C[kind] += 1; worst = 'one moment'
    for sy, (q0, e, at, vy) in snap.items():
        lo, hi = np.searchsorted(T, at - LATE, 'right'), np.searchsorted(T, at + LINE + LATE, 'right')
        b = np.zeros(4096, np.uint8); b[AD[:lo]] = DA[:lo]; q = b; p = row(q, vy) == x[sy]; hit = p.copy(); ok = p.all(); when = lo
        for j in range(lo, hi):
            if ok: break
            if q[AD[j]] == DA[j]: continue
            q[AD[j]] = DA[j]; p = row(q, vy) == x[sy]; hit |= p; ok = p.all(); when = j
        if ok: rows['one moment'] += 1; far[int((T[when] - at) // 96) if when < len(T) else 0] += 1
        elif hit.all(): rows['change inside the line'] += 1; worst = 'change inside a line' if worst == 'one moment' else worst
        else: rows['not explained'] += 1; worst = 'NOT EXPLAINED'; bads.append((i, sy, int((~hit).sum())))
    C[worst] += 1
    if not whole: rest.append((i, worst, int(diff.sum())))
print(f"lines: own drawing of MAME's memory, line by line, equals MAME's picture: {own[1]} of {own[0]} different pictures")
print(f"lines: pictures {C['pictures']}, equal {C['equal']}, unequal {C['pictures'] - C['equal']}: whole lines of neighbours {C['whole lines of neighbours']}, something else {C['something else']}")
print(f"lines: cause: MAME's memory a moment earlier or later {C['one moment']}, the same with a change inside a line {C['change inside a line']}, not explained {C['NOT EXPLAINED']} {bads[:20]}")
print(f"lines: lines that differ: {dict(rows)}, distance in half lines {dict(sorted(far.items()))}")
print('lines: something else:', dict(Counter(w for _, w, _ in rest)), 'lines in each', dict(Counter(n for _, _, n in rest)), [i for i, _, _ in rest][:40])
