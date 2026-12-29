#!/usr/bin/env python3
"""compare_flip.py <run without flip> <run with flip> <first> <last> [rom.bin]

Two runs of the same play, Flip Screen off and on. Every picture of the second is turned by half a
turn and compared with the first. Where dots differ, the memory at the end of that picture is drawn
again with the processors stopped: a change made while the picture was drawn shows in only one of
the two, because they are drawn from opposite ends."""
import os, subprocess, sys, tempfile
import numpy as np
a, b, lo, hi = sys.argv[1], sys.argv[2], int(sys.argv[3]), int(sys.argv[4]); rom = sys.argv[5] if len(sys.argv) > 5 else None
TB = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'obj/tb')
def ppm(f):
    d = open(f, 'rb').read(); return np.frombuffer(d[d.index(b'255\n') + 4:], np.uint8).reshape(224, 256, 3)
def still(ram, tmp):
    subprocess.run([TB, rom, '3', tmp + '/s', 'first=2', 'state=' + ram], check=True, stdout=subprocess.DEVNULL); return ppm(tmp + '/s_00002.ppm')
n = same = ram = dots = known = 0; bad = []
with tempfile.TemporaryDirectory() as tmp:
    for k in range(lo, hi + 1):
        fa, fb = f'{a}_{k:05d}', f'{b}_{k:05d}'
        if not (os.path.exists(fa + '.ppm') and os.path.exists(fb + '.ppm')): continue
        n += 1; ram += open(fa + '.ram', 'rb').read() == open(fb + '.ram', 'rb').read()
        p, q = ppm(fa + '.ppm'), ppm(fb + '.ppm')[::-1, ::-1]; d = (p != q).any(2)
        if not d.any(): same += 1; continue
        c = int(d.sum()); dots += c; e = -1
        if rom:
            s = still(fa + '.ram', tmp); e = int((d & (p != s).any(2) & (q != s).any(2)).sum()); known += e == 0
        r = np.flatnonzero(d.any(1)); bad.append((k, c, int(r[0]), int(r[-1]), e))
print(f'{same} of {n} pictures are exact half turns, memory equal in {ram}; {len(bad)} differ, {dots} dots in all')
if rom: print(f'in {known} of the {len(bad)} every differing dot shows the final memory in one of the two pictures')
for x in bad if '-v' in os.environ.get('SHOW', '') else [x for x in bad if x[4]]: print('  picture %d: %d dots, lines %d to %d, %d in neither' % x)
