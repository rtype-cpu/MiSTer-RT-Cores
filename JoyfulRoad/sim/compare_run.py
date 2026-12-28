#!/usr/bin/env python3
"""compare_run.py <capture folder> <simulation prefix> [image [flip]]: the picture memory (sprites,
text, background, registers) of the simulation against MAME's, the writes to the latch, the
picture registers and the sound chips up to the moment where the shorter log ends, and with an
image also the core's own pictures against the model fed with the memory of the simulation.
Where the program still writes while the picture is shown, each line may be the one of the
memory before or after; such pictures are counted apart. So are sprite dots left in the line
buffer: BF07 bit 7 cleared in the middle of a line moves the place that is wiped by one double
dot, and the dot that was skipped is shown again two lines later. The core does this; whether
the board does is not known."""
import glob, os, re, sys
import numpy as np
def put(s, a, d):
    if a < 0xb800: s[a - 0xa000] = d
    elif a < 0xbc00: s[a - 0xa000] = d
    elif a < 0xbe00: s[0x1c00 + (a & 255)] = d
    elif a >> 8 == 0xbe and a & 3 == 1: n = a >> 4 & 7; s[0x1d04] = s[0x1d04] & ~(1 << n) & 255 | (d & 1) << n
    elif a >> 8 == 0xbf and a & 4: s[0x1d00 + (a & 3)] = d
def replay(M, start, j, raw, lines):
    """the lines that no memory between the start of the line before (its sprites) and the end of the line explains"""
    s = start.copy(); T = [(-1e9, s.copy())]; jump = {}; END = max(lines) + 2
    for l in open(sim + '.vt'):
        f, v, h, a, d = l.split(); f = int(f)
        if f < j - 1: continue
        if f > j: break
        v, h = int(v), int(h); t = v + h / 474 - (262 if v >= 240 or f == j - 1 else 0)      # lines since the picture's first
        if f == j - 1 and (v, h) <= (223, 443): continue
        if t > END: break
        if a == 'BF07' and s[0x1d03] & 128 and not int(d, 16) & 128 and v < 240 and h < 320 and f == j: jump[v + 2] = h
        o = s.copy(); put(s, int(a, 16), int(d, 16))
        if (o != s).any(): T.append((t, s.copy()))
    times = np.array([x for x, _ in T]); pics = {}; bad, again = [], []
    for y in lines:
        i0, i1 = (int(np.searchsorted(times, q, 'right')) - 1 for q in (y - 1.4, y + 1)); hit = np.zeros(320, bool)
        for i in range(i0, i1 + 1):
            if i not in pics: m = M.draw(T[i][1].tobytes()); pics[i] = m if (T[i][1][0x1d04] ^ FLIP) & 16 else m[::-1, ::-1]
            hit |= (raw[y] == pics[i][y]).all(1)
        miss = np.flatnonzero(~hit)
        if len(miss) and len(miss) <= 2 and y in jump and abs(miss - jump[y]).max() <= 3: again.append(y)
        elif len(miss): bad.append(y)
    return bad, again
cap, sim = sys.argv[1:3]; fail = 0; FLIP = 16 * (len(sys.argv) > 4); HZ = 7.5e6 / 474 / 262
S = {int(f[-9:-4]): np.fromfile(f, np.uint8) for f in glob.glob(sim + '_[0-9]*.ram')}
n = same = 0; off = {}; bad = []
for f in sorted(glob.glob(cap + '/f*_ram.bin')):
    k = int(re.search(r'f(\d+)_ram', f)[1]); m = np.fromfile(f, np.uint8); near = [j for j in S if abs(j - k) <= 4]
    if len(near) < 9: continue
    d = min((int((m != S[j]).sum()), abs(j - k), j) for j in near); n += 1; same += d[0] == 0
    if d[0]: bad.append(f'{k}:{d[0]}')
    else: off[d[2] - k] = off.get(d[2] - k, 0) + 1
fail += n - same
print(f'{same} of {n} memory pictures equal, frames apart {off}')
if bad: print(' different (frame:bytes)', *bad[:40])
# the main memory (8000-83FF) of the same frame; the program may be a few instructions further in one of them
R = [(int(re.search(r'f(\d+)_main', f)[1]), f) for f in sorted(glob.glob(cap + '/f*_main.bin'))]; R = [(k, np.fromfile(f, np.uint8), f'{sim}_{k:05d}.main') for k, f in R]
R = [(k, np.flatnonzero(m != np.fromfile(g, np.uint8))) for k, m, g in R if os.path.exists(g)]
if R:
    print(f'{sum(not len(x) for _, x in R)} of {len(R)} pictures of the main memory equal, {sum(not (x < 0x3e0).any() for _, x in R)} but for the stack (83E0-83FF)'); w = [(k, x) for k, x in R if (x < 0x3e0).any()]
    if w: print(' different (frame:addresses)', *(f"{k}:{'+'.join('%X' % (0x8000 + a) for a in x[:6])}{'...' if len(x) > 6 else ''}" for k, x in w[:30]))
def log(f):
    L = [l.split() for l in open(f)][:-1]                  # the last line may be cut off
    return [(float(l[0]), l[1], l[2]) for l in L if len(l) == 3]
A, B = log(cap + '/writes.txt'), log(sim + '.log'); end = min(A[-1][0], B[-1][0]) - 2 / HZ
def by(L):
    r = {}
    for t, k, v in L: r.setdefault(k, []).append((t, v))
    return r
a, b = by(A), by(B); out = []; tot = 0
for r in sorted(set(a) | set(b)):
    x, y = a.get(r, []), b.get(r, []); m = min(len(x), len(y)); s = next((i for i in range(m) if x[i][1] != y[i][1]), m)
    nx, ny = (sum(t < end for t, _ in q) for q in (x, y)); tot += ny
    # as many writes on both sides; one that falls on the moment itself may be on either side
    ok = s >= max(nx, ny) and abs(nx - ny) <= 1; fail += not ok
    out.append(f'{r} {s} equal, {nx}/{ny}' + ('' if ok else ' !'))
print(f'writes until {end:.1f} s (frame {end * HZ:.0f}), {tot} by the core, MAME/core: ' + ', '.join(out))
if len(sys.argv) > 3:
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); from model import Model
    M = Model(open(sys.argv[3], 'rb').read()); ok = late = left2 = tot = 0
    for f in sorted(glob.glob(sim + '_[0-9]*.ppm')):
        j = int(f[-9:-4])
        if j not in S or j - 1 not in S or j + 1 not in S or j < 12: continue
        raw = np.frombuffer(open(f, 'rb').read()[-240 * 320 * 3:], np.uint8).reshape(240, 320, 3); tot += 1; e = []
        for i in (j, j - 1, j + 1):
            p = raw if (S[i][0x1d04] ^ FLIP) & 16 else raw[::-1, ::-1]; q = (p != M.draw(S[i].tobytes())).any(2).sum(1)
            e.append(q if (S[i][0x1d04] ^ FLIP) & 16 else q[::-1])            # errors by line, in the order of the scan
            if i != j + 1 and not e[-1].any(): ok += 1; break
        else:
            lines = np.flatnonzero(np.min(e, 0)); first = np.flatnonzero(e[0])
            if len(lines) and os.path.exists(sim + '.vt'):           # the writes with their time: each dot from the memory of its moment
                bad, again = replay(M, S[j - 1], j, raw, lines); lines = np.array(bad, int)
                if len(again) and not len(bad): left2 += 1; print(f' picture {j}: written while shown, and a sprite dot of two lines before shown again in line', *again); continue
            if not len(lines): late += 1; print(f' picture {j}: written while shown, scan lines {first[0]}-{first[-1]} as the memory was when they were drawn')
            else: fail += 1; print(f' picture {j}: {e[0].sum()} dots in scan lines {first[0]}-{first[-1]} differ; in {len(lines)} lines ({lines[0]}-{lines[-1]}) no memory explains them')
    print(f'{ok} of {tot} pictures of the running core as the model draws them, {late} more line by line, {left2} more but for a sprite dot shown again')
print('RESULT', ('equal' if not fail else f'{fail} differences') + (f', {left2} pictures with a sprite dot shown again' if len(sys.argv) > 3 and left2 else ''))
