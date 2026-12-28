#!/usr/bin/env python3
"""compare_flip.py <prefix without flip> <prefix with flip> <tb> <ROM image> <work folder> [first second]
Two runs of tb with trace=1 ram=2 every=1 log= and draw=, one with flip=1. Compares every picture with the
other one turned by 180 degrees. A picture that isn't the exact half turn is drawn again from the memory at
the start and at the end of its drawing, with the processors stopped, once without and once with flip."""
import glob, os, subprocess, sys
import numpy as np
A, B, tb, rom, work = sys.argv[1:6]; os.makedirs(work, exist_ok=True)
pic = lambda f: np.fromfile(f, np.uint8).reshape(208, 256, 3)
turn = lambda p: p[::-1, ::-1]
raw = lambda f: open(f, 'rb').read()
nums = [int(f[-9:-4]) for f in sorted(glob.glob(A + '_*.rgb'))]
other = [int(f[-9:-4]) for f in sorted(glob.glob(B + '_*.rgb'))]
print(f'pictures: {len(nums)} without and {len(other)} with Flip Screen, numbers {nums[0]} to {nums[-1]}, the same numbers: {nums == other}')
def draws(f):
    d = {}
    for l in open(f):
        t = l.split()
        if len(t) == 6: d.setdefault(int(t[0]), []).append((int(t[1]), int(t[2]), t[3], t[4], t[5]))
    return d
da, db = draws(A + '.draw'), draws(B + '.draw')
bad = []; mem = still = still_ok = alike = p2 = 0
for n in nums:
    a, b = pic(f'{A}_{n:05d}.rgb'), pic(f'{B}_{n:05d}.rgb')
    ok = np.array_equal(turn(a), b); alike += np.array_equal(a, b)
    ra = raw(f'{A}_{n:05d}.ram'); mem += ra == raw(f'{B}_{n:05d}.ram') and raw(f'{A}_{n:05d}.ram0') == raw(f'{B}_{n:05d}.ram0')
    p2 += ra[0x7c11] >> 3 & 1
    if n not in da: still += 1; still_ok += ok
    if not ok: bad.append((n, int((turn(a) != b).any(2).sum())))
print(f'exactly the half turn: {len(nums) - len(bad)} of {len(nums)}')
print(f'not turned at all (the same picture in both): {alike}; pictures that the program itself turns (turn of player 2): {p2}')
print(f'picture memory not changed while the lines were drawn: {still} pictures, the half turn in {still_ok} of them')
print(f'picture memory at the start and the end of the drawing the same in both runs: {mem} of {len(nums)}')
la, lb = raw(A + '.log'), raw(B + '.log')
lines = la.decode().splitlines(); kinds = {}
for l in lines: k = l.split()[1].split('_')[0]; kinds[k] = kinds.get(k, 0) + 1
print(f'log of both runs, with the time to 25 ns: {"the same" if la == lb else "NOT the same"}, {len(lines)} lines: ' + ', '.join(f'{v} {k}' for k, v in sorted(kinds.items())))
print('  (int: interrupts taken; picture: a sum of all memory of the three processors and one of the sound, for every picture)')
print(f'changes of the picture memory while the lines are drawn: the same in both runs: {da == db}')
if not bad: print('no other pictures'); sys.exit()
for w in ('ram0', 'ram'):
    os.makedirs(f'{work}/{w}', exist_ok=True); names = []
    for n, _ in bad:
        t = f'{work}/{w}/f{n:05d}.ram'; names.append(t)
        if not os.path.exists(t): os.symlink(os.path.abspath(f'{A}_{n:05d}.{w}'), t)
    open(f'{work}/{w}/list', 'w').write('\n'.join(names) + '\n')
    for f in (0, 1): subprocess.run([tb, rom, '1', f'{work}/{w}/d{f}', f'flip={f}', f'states={work}/{w}/list'], check=True, stdout=subprocess.DEVNULL)
fz = lambda w, f, n: pic(f'{work}/{w}/d{f}_{n:05d}.rgb')
allok = changed = inside = 0; rows = []
for n, d in bad:
    s0, s1, e0, e1 = fz('ram0', 0, n), fz('ram0', 1, n), fz('ram', 0, n), fz('ram', 1, n)
    froz = np.array_equal(turn(s0), s1) and np.array_equal(turn(e0), e1); allok += froz
    a, b = pic(f'{A}_{n:05d}.rgb'), pic(f'{B}_{n:05d}.rgb'); c = da.get(n, []); changed += bool(c)
    eq = lambda p, q: (p == q).all(2)
    out = int((~(eq(a, s0) | eq(a, e0))).sum() + (~(eq(b, s1) | eq(b, e1))).sum()); inside += out == 0
    rows.append(f'{n:6d} | {d:6d} | {len(c):5d} | {min((x[0] for x in c), default=0):3d} to {max((x[0] for x in c), default=0):3d} | {"yes" if froz else "NO"} | {out}')
print(f'\nthe other {len(bad)}: picture memory changed while the lines were drawn in {changed} of them')
print(f'  drawn from the memory standing still, at the start and at the end of the drawing: exactly the half turn in {allok} of {len(bad)}')
print(f'  every dot of the two running pictures is the one of the start or of the end: {inside} of {len(bad)}')
print('picture | dots that differ | changes while drawing | in lines | half turn when the memory stands still | dots like neither start nor end')
print('\n'.join(rows))
# The same pictures put together dot by dot: each dot from the memory as it was when the beam was there. That memory is the
# one of the start and the changes of the log up to then. A change during the dot itself may or may not count.
def place(a):
    if a < 0xf400: return a - 0x8000
    if a >= 0xf780: return 0x7c00 + (a & 7)
    if a == 0xf402: return 0x7c11
    return 0x7c08 + 3 * ((a >> 7 & 3) - 1) + (a & 3) if a & 3 != 3 else None
line = np.arange(8, 216)[:, None] * 1000 + np.arange(256)[None, :]
print('\nput together from the memory at the moment of each dot:')
for n, _ in bad:
    m = bytearray(raw(f'{A}_{n:05d}.ram0')); c = da.get(n, []); os.makedirs(f'{work}/s{n}', exist_ok=True); names = []; ok = True
    for i in range(len(c) + 1):
        if i:
            q = place(int(c[i - 1][2], 16))
            if q is None: ok = False; break
            m[q] = int(c[i - 1][4], 16)
        names.append(f'{work}/s{n}/f{i:05d}.ram'); open(names[-1], 'wb').write(m)
    if not ok: print(f'  {n}: a port changed its direction, not done'); continue
    end = bytes(m) == raw(f'{A}_{n:05d}.ram')            # work memory (7400-7BFF) isn't in the log and isn't drawn
    end = end or bytes(m[:0x7400] + m[0x7c00:]) == raw(f'{A}_{n:05d}.ram')[:0x7400] + raw(f'{A}_{n:05d}.ram')[0x7c00:]
    open(f'{work}/s{n}/list', 'w').write('\n'.join(names) + '\n'); t = np.array([x[0] * 1000 + x[1] for x in c]); res = []
    for f, P in ((0, A), (1, B)):
        subprocess.run([tb, rom, '1', f'{work}/s{n}/d{f}', f'flip={f}', f'states={work}/s{n}/list'], check=True, stdout=subprocess.DEVNULL)
        S = np.stack([pic(f'{work}/s{n}/d{f}_{i:05d}.rgb') for i in range(len(c) + 1)]); r = pic(f'{P}_{n:05d}.rgb')
        y, x = np.indices(line.shape); good = np.zeros(line.shape, bool)
        for side in ('left', 'right'): good |= (S[np.searchsorted(t, line, side), y, x] == r).all(2)
        res.append(int((~good).sum()))
    print(f'  {n}: {len(c)} changes lead from the memory at the start to the one at the end: {end}; dots that are not as expected: {res[0]} without, {res[1]} with Flip Screen')
