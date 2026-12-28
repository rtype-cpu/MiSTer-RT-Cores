#!/usr/bin/env python3
"""compare_run.py <MAME capture folder> <simulation folder>    pictures, memory and writes of a whole run"""
import glob, os, sys, subprocess
import numpy as np
cap, sim = sys.argv[1:3]; here = os.path.dirname(os.path.abspath(__file__))
print(subprocess.run([sys.executable, here + '/compare_pix.py', cap, sim], capture_output=True, text=True).stdout.rstrip())
PARTS = [('work', 0, 0x400), ('radar', 0x400, 0x800), ('text', 0x800, 0xc00), ('objects', 0xc00, 0xd00), ('left', 0xd00, 0x1500), ('right', 0x1500, 0x1d00),
         ('centre', 0x1d00, 0x2500), ('work 2', 0x2500, 0x2900), ('outputs', 0x2900, 0x2910), ('outputs 2', 0x2910, 0x2920), ('to 2', 0x2920, 0x2924)]
n = eq = st = 0; parts = {}; first = None
for f in sorted(glob.glob(cap + '/f*_ram.bin')):
    s = f'{sim}/{os.path.basename(f)}'
    if not os.path.exists(s): continue
    a, b = np.fromfile(f, np.uint8), np.fromfile(s, np.uint8); a[0x290d] = b[0x290d] = 0; n += 1
    if (a[:0x2924] == b[:0x2924]).all(): eq += 1; continue
    # The programs start with SP = 4400 and 43FF. What lies below the stack pointer depends on the moment of an interrupt.
    k = np.nonzero(a[:0x2924] != b[:0x2924])[0]
    if (((k >= 0x3d0) & (k < 0x400)) | ((k >= 0x28d0) & (k < 0x2900))).all(): st += 1; continue
    for p, i, j in PARTS:
        k = np.nonzero(a[i:j] != b[i:j])[0]
        if len(k): parts.setdefault(p, []).append((os.path.basename(f)[:6], len(k), hex(k[0])))
print(f'{n} memory dumps compared, {eq} equal, {st} differ only in the stacks')
for p, l in parts.items(): print(f'  {p}: {len(l)} dumps, first {l[0][0]}: {l[0][1]} bytes from {l[0][2]}')
def load(p):
    d = {'main': [], 'second': [], 'sound': [], 'collision': []}
    for l in open(p):
        if len(l.split()) != 5: continue                          # the run is still going
        t, fr, ln, w, v = l.split()
        k = 'sound' if w[:2] == 'ay' else 'second' if w[0] == 's' else 'collision' if w[:4] == 'rcol' else 'main'
        d[k].append((w, v, float(t), int(fr)))
    return d
A, B = load(cap + '/writes.txt'), load(sim + '/writes.txt')
end = min(max([x[3] for k in A.values() for x in k] or [0]), max([x[3] for k in B.values() for x in k] or [0])) - 1
for k in A:
    a, b = ([x for x in d[k] if x[3] < end] for d in (A, B)); m = min(len(a), len(b))
    i = next((i for i in range(m) if a[i][:2] != b[i][:2]), m)
    late = [b[j][2] - a[j][2] for j in range(i)] or [0]
    print(f'{k}: MAME {len(a)}, simulation {len(b)}, equal up to number {i}' + (f' (frame {a[i][3]}: MAME {a[i][:2]}, simulation {b[i][:2]})' if i < m else ' = all' if len(a) == len(b) else ' (one side has more)')
          + f'; simulation later by {min(late):.1f} to {max(late):.1f} us')
