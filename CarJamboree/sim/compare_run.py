#!/usr/bin/env python3
"""compare_run.py <capture folder> <simulation prefix>: the memory of the simulation (picture memory,
sprites, registers and work RAM) against MAME's on the same frame, and the bytes sent to the
sound part and to the sound chips. The top 64 bytes of the work RAM are left out, they are the
stack: the interrupt finds the waiting program a few instructions earlier or later."""
import glob, os, re, sys
cap, sim = sys.argv[1:3]
n = same = work = 0; bad = []
for f in sorted(glob.glob(cap + '/f*_ram.bin')):
    k = int(re.search(r'f(\d+)_ram', f)[1]); g = f'{sim}_{k:05d}.ram'
    if not os.path.exists(g): continue
    a, b = open(f, 'rb').read(), open(g, 'rb').read(); a = bytearray(a); a[0x900:0x903] = [x & 1 for x in a[0x900:0x903]]; n += 1
    p = sum(x != y for x, y in zip(a[:0x903], b[:0x903])); w = sum(x != y for x, y in zip(a[0x903:-64], b[0x903:-64])); same += p == 0; work += w == 0
    if p or w: bad.append((k, p, w))
print(f'{n} samples: picture memory equal in {same}, work RAM in {work}')
if bad: print('  others (frame, bytes different in picture memory, work RAM):', bad[:12], '...' if len(bad) > 12 else '')
def log(f):
    r = {}
    for l in open(f):
        t = l.split()
        if len(t) != 3 or not t[0][0].isdigit(): continue
        if len(t) == 3 and t[0][0].isdigit() and re.match('ay|snd|reg[567]$', t[1]): r.setdefault(t[1], []).append((float(t[0]), t[2]))
    for k in r:                                  # only changes of a register count, from 00 at the start
        if k[:3] == 'reg': r[k] = [x for i, x in enumerate(r[k]) if int(x[1], 16) & 1 != (int(r[k][i - 1][1], 16) & 1 if i else 0)]
    return r
A, B = log(cap + '/writes.txt'), log(sim + '.log')
if os.path.exists(os.path.dirname(sim) + '/boot.log') and not sim.endswith('boot'):
    for k, v in log(os.path.dirname(sim) + '/boot.log').items(): B[k] = v + B.get(k, [])
out = []; late = []
for r in sorted(set(A) | set(B)):
    a, b = A.get(r, []), B.get(r, []); m = min(len(a), len(b)); s = next((i for i in range(m) if a[i][1] != b[i][1]), m)
    out.append(f'{r} {s}/{m}'); late += [abs(a[i][0] - b[i][0]) for i in range(s)]
print('  writes in the same order: ' + ', '.join(out) + f'; most apart {max(late) * 1000 if late else 0:.2f} ms')
