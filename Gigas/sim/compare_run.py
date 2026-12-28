#!/usr/bin/env python3
"""Compares one run of the board simulation with the same run in MAME.
usage: compare_run.py <capture folder> <simulation folder>
Pictures: every MAME picture against the simulated ones near it (the two may be
a few frames apart). A flip run is compared with MAME's attract pictures turned by
180 degrees, because MAME draws the turned sprites of some games 16 lines off.
Sound: the bytes sent to each chip, in order."""
import glob, os, re, sys
cap, sim = sys.argv[1:3]
S = {int(re.findall(r'(\d+)\.ppm$', f)[0]): f for f in glob.glob(os.path.join(sim, 's_*.ppm'))}
def bgra(f): b = open(f, 'rb').read(); r = bytearray(len(b) // 4 * 3); r[0::3], r[1::3], r[2::3] = b[2::4], b[1::4], b[0::4]; return bytes(r)
def ppm(f): return open(f, 'rb').read()[-256 * 224 * 3:]
def turn(m): return b''.join(m[i:i + 3] for i in range(len(m) - 3, -1, -3))
flip = os.path.basename(os.path.abspath(cap)) == 'flip'; cap = os.path.abspath(cap)
total = exact = 0
for f in sorted(glob.glob(os.path.join(cap, 'f*_pix.bin'))):
    n = int(re.findall(r'f(\d+)_pix', f)[0]); m = bgra(f) if not flip else turn(bgra(f.replace('/flip/', '/attract/'))); best = None
    for k in sorted((k for k in S if abs(k - n) <= 5), key=lambda k: abs(k - n)):
        s = ppm(S[k])
        d = 0 if s == m else sum(m[i:i + 3] != s[i:i + 3] for i in range(0, len(m), 3))
        if best is None or d < best[0]: best = (d, k)
        if d == 0: break
    if best is None: continue
    total += 1; exact += best[0] == 0
    if best[0]: print(f'MAME picture {n}: nearest simulated {best[1]}, {best[0]} of 57344 dots differ')
def writes(f):
    r = {}
    for l in open(f):
        t, k, v = l.split(); r.setdefault(k, []).append((float(t), v))
    return r
A, B = writes(os.path.join(cap, 'writes.txt')), writes(os.path.join(sim, 's_writes.txt')); 
# the simulation also lists the latch's value at the start
if B.get('latch', [None])[0] == (0.0, '00'): del B['latch'][0]
sound = []
for k in sorted(set(A) | set(B)):
    a, b = A.get(k, []), B.get(k, []); n = min(len(a), len(b)); same = next((i for i in range(n) if a[i][1] != b[i][1]), n)
    late = max((abs(a[i][0] - b[i][0]) for i in range(same)), default=0)
    sound.append(f'{k} {same}/{n} (up to {late * 1000:.1f} ms apart)')
    if same < n: print(f'{k}: write {same} differs: MAME {a[same]}, simulation {b[same]}')
print(f'{exact} of {total} pictures exact; writes: ' + ', '.join(sound))
