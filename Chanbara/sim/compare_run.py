#!/usr/bin/env python3
"""compare_run.py <capture folder, every frame> <simulation prefix>: whole runs from power-on.
Picture memory, pictures and the bytes sent to the sound chip."""
import glob, sys
from lib import *
cap, sim = sys.argv[1:3]; limit = int(sys.argv[3]) if len(sys.argv) > 3 else 10**9
R = lambda f: open(f, 'rb').read()
core = sorted(int(f[-9:-4]) for f in glob.glob(sim + '_*.ram')); core = [n for n in core if 0 < n < limit]  # picture 0 is cut short
mame = {int(f[-9:-4]): R(f) for f in glob.glob(cap + '/f*.ram')}
off = 0; offs = {}; same = eq = near = 0; bad = []; none = []; work = 0
for n in core[:-1]:
    a = R(f'{sim}_{n:05d}.ram')
    d = next((d for d in sorted(range(off - 40, off + 41), key=lambda d: abs(d - off)) if n + d in mame and mame[n + d][0x800:] == a[0x800:]), None)
    p = ppm(f'{sim}_{n:05d}.ppm'); hit = None
    for e in ([d] if d is not None else []) + [off, off - 1, off + 1]:
        q = f'{cap}/f{n + e:05d}.pix'
        try: m = mame_picture(q)
        except FileNotFoundError: continue
        c = int((p != m).any(2).sum())
        if hit is None or c < hit[0]: hit = (c, e)
        if c == 0: break
    if d is not None: same += 1; off = d; offs[d] = offs.get(d, 0) + 1; work += sum(x != y for x, y in zip(a[:0x700], mame[n + d][:0x700])) < 16
    else: none.append(n)
    if hit and hit[0] == 0: eq += 1
    else: bad.append((n, hit))
print(f'{len(core) - 1} frames; picture memory equal to a MAME frame in {same} (frames apart: {offs}), first without: {none[:8]}')
print(f'pictures equal {eq}; not equal: {len(bad)}; first {bad[:8]}; largest {sorted(bad, key=lambda b: -(b[1] or (0,0))[0])[:5]}')
def ym(f): return [tuple(l.split()[2:]) for l in open(f) if ' ym0 ' in l and len(l.split()) == 4]
A, B = ym(cap + '/writes.txt'), ym(sim + '.log')[:-1]
# timer writes and bytes that only depend on the speed of the interrupt are left out
A, B = ([w for w in x if w[0] not in ('26', '27', '0e', '0f')] for x in (A, B))
m = min(len(A), len(B)); s = next((i for i in range(m) if A[i] != B[i]), m)
print(f'YM2203: first {s} of {m} sound writes equal')
# the program slides pitch and level in step with the interrupt, so only the order of the notes is fixed
K = [[w for w in x if w[0] == '28' or w[0][0] in 'ab'] for x in (A, B)]; m = min(map(len, K))
s = next((i for i in range(m) if K[0][i] != K[1][i]), m); print(f'first {s} of {m} key and note writes equal')
print('not equal:', ' '.join(f'{n}:{h[0] if h else "-"}' for n, h in bad))
print('memory without an equal:', *none)
