#!/usr/bin/env python3
"""compare_run.py <capture folder> <simulation prefix> [image]: the picture memory (sprites,
text, background, scroll) of the simulation against MAME's, the bytes sent to the sound chips,
and with an image also the core's own pictures against a model fed with the matching memory.
Only the first 201 (hex) bytes of the sprite list are copied by the board, so all is compared."""
import glob, os, re, sys
import numpy as np
cap, sim = sys.argv[1:3]
S = {int(f[-9:-4]): np.fromfile(f, np.uint8) for f in glob.glob(sim + '_*.ram')}
n = same = 0; off = {}; bad = []
for f in sorted(glob.glob(cap + '/f*_ram.bin')):
    k = int(re.search(r'f(\d+)_ram', f)[1]); m = np.fromfile(f, np.uint8); near = [j for j in S if abs(j - k) <= 7]
    if len(near) < 12: continue
    d = min((int((m != S[j]).sum()), abs(j - k), j) for j in near); n += 1; same += d[0] == 0
    if d[0]: bad.append(f'{k}:{d[0]}')
    else: off[d[2] - k] = off.get(d[2] - k, 0) + 1
print(f'{same} of {n} memory pictures equal, frames apart {off}'); 
if bad: print(' different (frame:bytes)', *bad[:40])
def log(f):
    r = {}
    for l in open(f):
        t = l.split()
        if len(t) == 3: r.setdefault(t[1], []).append(t[2])
    return r
A, B = log(cap + '/writes.txt'), log(sim + '.log'); out = []
for r in sorted(set(A) | set(B)):
    if r.startswith('dma'): continue
    a, b = A.get(r, []), B.get(r, []); m = min(len(a), len(b)); s = next((i for i in range(m) if a[i] != b[i]), m)
    out.append(f'{r} {s}/{m}' + ('' if s == m else ' !'))
print('writes in the same order: ' + ', '.join(out))
if len(sys.argv) > 3:
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); from model import Model
    M = Model(open(sys.argv[3], 'rb').read()); ok = tot = 0
    for f in sorted(glob.glob(sim + '_*.ppm')):
        j = int(f[-9:-4])
        if j not in S or j < 12: continue
        p = np.frombuffer(open(f, 'rb').read()[-224 * 256 * 3:], np.uint8).reshape(224, 256, 3)
        d = min(int((p != M.draw(S[i].tobytes(), 'board')).any(2).sum()) for i in (j, j - 1) if i in S); tot += 1; ok += d == 0
        if d: print(f' picture {j}: {d} dots differ from the memory of the same moment')
    print(f'{ok} of {tot} pictures of the running core as the model draws them')
