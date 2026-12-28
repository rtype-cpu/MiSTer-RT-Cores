#!/usr/bin/env python3
"""compare_run.py <mame folder> <simulation prefix> [folder with state pictures]
Pictures, memory and the writes to the sound chips and between the processors of
a run with rate=1. Pictures of MAME stay upright when the program turns them for
player 2; the core turns them, so they are turned back here first.
The state pictures are those of tb states=: the picture circuit fed with MAME's
memory of the moment in which MAME draws."""
import glob, os, re, sys
import numpy as np
cap, sim = sys.argv[1:3]; stat = sys.argv[3] if len(sys.argv) > 3 else None
REGS = 0x7c00
# The program saves IX and IY on its stack before it has set them. At power-on they
# are FFFF in MAME and 0000 in the core, so a few old bytes of the stack page differ.
STACK = slice(0x7b80, 0x7c00)
def where(i):                                           # place in the file -> address of the main processor
    if i >= REGS: return f'register {i - REGS}'
    return hex(i + (0x8000 if i < 0x5800 else 0x8000 if i < 0x7400 else 0x8400))
def wild(ram):
    # dots of town tiles with an attribute above 2. The game has no such tiles, but with 255 taxis
    # its row of taxis runs over into this layer. MAME takes the remainder, the core two bits.
    at = np.frombuffer(ram, np.uint8)[0x6800:0x6c00].reshape(32, 32)
    y = (np.arange(8, 216) + ram[REGS + 5]) % 256 // 8; x = (np.arange(256) + ram[REGS + 4]) % 256 // 8
    return (at[y][:, x] > 2).reshape(-1)
n = same = turned = sn = ss = wn = 0; bad = []; sbad = []; mem = []; ns = nm = 0
pic = lambda f, k: np.fromfile(f, np.uint8).reshape(-1, k)
for f in sorted(glob.glob(cap + '/f*.pix')):
    k = int(re.search(r'f(\d+)\.pix', f)[1]); g = f'{sim}_{k:05d}.rgb'
    a = pic(f, 4)[:, 2::-1]; r = f[:-3] + 'ram'
    if stat and os.path.exists(f'{stat}/s_{k:05d}.rgb'):
        b = pic(f'{stat}/s_{k:05d}.rgb', 3)
        if open(r, 'rb').read()[REGS + 17] & 8: b = b[::-1]
        d = int((a != b).any(1).sum()); sn += 1; ss += d == 0
        if d: sbad.append((k, d))
    if not os.path.exists(g): continue
    b = pic(g, 3); h = g[:-3] + 'ram'
    if os.path.exists(h) and open(h, 'rb').read()[REGS + 17] & 8: b = b[::-1]; turned += 1
    d = int((a != b).any(1).sum()); n += 1; same += d == 0
    if d:
        bad.append((k, d)); wn += not ((a != b).any(1) & ~wild(open(r, 'rb').read())).any()
    if os.path.exists(r) and os.path.exists(h):
        x, y = (np.fromfile(q, np.uint8) for q in (r, h)); s, u = x[STACK], y[STACK]; s[(s == 255) & (u == 0)] = 0
        if not y[REGS + 16] & 4: x[REGS + 14] = y[REGS + 14]      # the write to F584 (docs/picture.md), object 3 is off
        e = int((x != y).sum()); nm += 1; ns += e == 0
        if e: mem.append((k, e, where(int(np.flatnonzero(x != y)[0]))))
print(f'  pictures: {same} of {n} equal' + (f' ({turned} of them turned for player 2)' if turned else ''))
if bad: print('    differ (number, dots):', bad[:12])
if wn: print(f'  {wn} of those differ only in town tiles that do not exist, {same + wn} of {n} equal without them')
if stat: print(f'  picture circuit with the memory of MAME: {ss} of {sn} equal')
if sbad: print('    differ (number, dots):', sbad[:12])
if nm: print(f'  memory: {ns} of {nm} equal')
if mem: print('    differ (number, bytes, first):', mem[:8])
def writes(f):
    r = {}
    for l in open(f):
        t = l.split()
        if len(t) < 3: continue                         # the last line of a run that is still going
        r.setdefault(re.sub(r'_.*', '', t[1]), []).append((float(t[0]), t[1] + ' ' + t[2]))
    return r
if not os.path.exists(sim + '.log'): sys.exit()          # only the state pictures
A, B = writes(cap + '/writes.log'), writes(sim + '.log')
for r in sorted(set(A) | set(B)):
    a, b = A.get(r, []), B.get(r, []); m = min(len(a), len(b)); s = next((i for i in range(m) if a[i][1] != b[i][1]), m)
    dt = sorted(abs(a[i][0] - b[i][0]) for i in range(s)) or [0]
    print(f'  {r} writes: first {s} of {m} equal (MAME {len(a)}, core {len(b)}), at most {dt[-1]*1000:.2f} ms apart, half of them within {dt[len(dt)//2]*1000:.2f} ms')
