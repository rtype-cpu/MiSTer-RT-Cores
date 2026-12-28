#!/usr/bin/env python3
"""compare_run.py <capture folder> <simulation prefix>: the memory of the simulation (picture
memory, picture register) against MAME's near the same frame, and the bytes sent to the sound chip."""
import glob, os, re, sys
cap, sim = sys.argv[1:3]
S = {int(f[-9:-4]): f for f in glob.glob(sim + '_*.ram')}
# characters, attributes and dots; the register's NMI bit is on or off depending on the moment
exact = len(S) > 1 and min(b - a for a, b in zip(sorted(S), sorted(S)[1:])) > 1      # made with mame=N
def shown(f):
    b = bytearray(open(f, 'rb').read()[:0x6501]); b[0x6500] &= 0x7f; return bytes(b)
def dist(a, b): return 0 if a == b else sum(x != y for x, y in zip(a, b))
n = same = work = 0; off = {}; worst = []
for f in sorted(glob.glob(cap + '/f*_ram.bin')):
    k = int(re.search(r'f(\d+)_ram', f)[1]); near = [j for j in S if abs(j - k) <= 7]
    if k not in S or (not exact and len(near) < 12): continue
    m = shown(f); d = min((dist(m, shown(S[j])), abs(j - k), j) for j in near); n += 1; same += d[0] == 0
    if d[2] == k and open(f, 'rb').read() == open(S[k], 'rb').read(): work += 1
    if d[0]: worst.append((k, d[2] - k, d[0]))
    else: off[d[2] - k] = off.get(d[2] - k, 0) + 1
print(f'{same} of {n} have the same picture memory, frames apart: {off}' + (f'; {work} also the same work RAM and register' if exact else ''))
if worst: print('others (frame, frames apart, bytes different):', worst[:12], '...' if len(worst) > 12 else '')
def ay(f):
    r = {}
    for l in open(f):
        t = l.split()
        if len(t) == 3 and re.match('ay[0-9A-F]$', t[1]): r.setdefault(t[1], []).append(t[2])
    return r
A, B = ay(cap + '/writes.txt'), ay(sim + '.log'); out = []
for r in sorted(set(A) | set(B)):
    a, b = A.get(r, []), B.get(r, []); m = min(len(a), len(b)); s = next((i for i in range(m) if a[i] != b[i]), m); out.append(f'{r} {s}/{m}')
print('sound writes in the same order: ' + ', '.join(out))
