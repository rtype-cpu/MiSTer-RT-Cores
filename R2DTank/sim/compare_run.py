#!/usr/bin/env python3
"""compare_run.py <mame folder> <simulation prefix>: memory, picture and the
writes to the chips. MAME draws a whole picture from the memory at the start of
the vertical blanking and only knows bank 0; the board draws line by line. So
the memory must be equal, and the simulation's picture is compared with a
picture drawn from MAME's memory, of the bank that is shown."""
import glob, os, re, sys
import numpy as np
cap, sim = sys.argv[1:3]
flips = len(sys.argv) > 3
def draw(m, b, flip):
    o = np.arange(0x400, 0x2000); o = 0x1fff - (o - 0x400) if flip else o
    v = m[b * 0x2000 + o]; c = m[0x4000 + b * 0x2000 + o] >> 5
    bits = np.unpackbits(v, bitorder='little' if flip else 'big')
    col = np.repeat(c, 8) * bits
    return np.stack([(col >> 2 & 1), (col >> 1 & 1), col & 1], 1).astype(np.uint8) * 255
n = rs = ps = ms = 0; ram = []; pic = []
for f in sorted(glob.glob(cap + '/f*.ram')):
    k = int(re.search(r'f(\d+)\.ram', f)[1]); g = f'{sim}_{k:05d}.'
    if not os.path.exists(g + 'rgb'): continue
    x, y = np.fromfile(f, np.uint8), np.fromfile(g + 'ram', np.uint8)
    x[0x4000:0x8000] &= 0xe0
    x[0x2d0:0x300] = y[0x2d0:0x300]          # stack: depends on the moment
    n += 1; e = np.flatnonzero(x[:0x8008] != y[:0x8008]); rs += len(e) == 0
    if len(e): ram.append((k, len(e), hex(e[0])))
    p = np.fromfile(g + 'rgb', np.uint8).reshape(-1, 3)
    if len(p) != 256 * 224: continue
    q = np.fromfile(f[:-3] + 'pix', np.uint8).reshape(-1, 4)[:, 2::-1]
    ms += min(int((q != draw(x, 0, fl)).any(1).sum()) for fl in (0, 1)) == 0
    d = min(int((p != draw(x, x[-1], fl)).any(1).sum()) for fl in (0, 1)); ps += d == 0
    if d: pic.append((k, d))
print(f'{rs} of {n} memory dumps equal, {ps} pictures equal; MAME picture = bank 0 of its memory in {ms}')
if ram: print('  memory that differs (number, bytes, first):', len(ram), ram[:8])
if pic: print('  pictures that differ (number, dots):', len(pic), pic[:8])
def writes(f):
    r = {}
    for l in open(f):
        t = l.split()
        if t[1] in ('read', 'frame'): continue
        r.setdefault(re.sub('_.*', '', re.sub(r'^(pia|crt).*', r'\1', t[1])), []).append((float(t[0]), t[1] + ' ' + t[2]))
    return r
A, B = writes(cap + '/writes.log'), writes(sim + '.log')
for r in sorted(set(A) | set(B)):
    a, b = A.get(r, []), B.get(r, []); m = min(len(a), len(b)); s = next((i for i in range(m) if a[i][1] != b[i][1]), m)
    dt = max((abs(a[i][0] - b[i][0]) for i in range(s)), default=0)
    print(f'  {r}: first {s} of {len(a)}/{len(b)} writes equal, at most {dt*1000:.2f} ms apart' + ('' if s == m else f' then at {a[s]} / {b[s]}'))
