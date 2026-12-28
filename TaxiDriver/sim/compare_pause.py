#!/usr/bin/env python3
"""compare_pause.py <log without pauses> <log with pauses> [pictures]
Logs of tb with trace=1. The writes to the sound chips and between the processors, the interrupts taken and
the sums of memory and sound of each picture have to be the same and in the same order."""
import itertools, sys
n = int(sys.argv[3]) if len(sys.argv) > 3 else None
def read(f):
    r = []
    for l in open(f):
        t = l.split(maxsplit=1)
        r.append((float(t[0]), t[1].strip()))
        if n and r[-1][1].startswith(f'picture {n} '): break
    return r
a, b = read(sys.argv[1]), read(sys.argv[2])
print(f'lines: {len(a)} without, {len(b)} with pauses')
def kind(s): k = s.split()[0]; return k if k.startswith('int') else 'pictures' if k == 'picture' else 'writes'
names = {'writes': 'writes', 'int_0': 'interrupts main', 'int_1': 'interrupts second', 'int_2': 'interrupts sound', 'pictures': 'pictures, memory and sound'}
for k, t in names.items():
    x, y = [s for _, s in a if kind(s) == k], [s for _, s in b if kind(s) == k]
    print(f'  {t}: {len(x)} without, {len(y)} with, same and in the same order: {x == y}')
d = next((i for i, (x, y) in enumerate(itertools.zip_longest(a, b)) if not x or not y or x[1] != y[1]), None)
print('  all of them in one row, the same order: ' + ('yes' if d is None else f'NO, from line {d + 1}: {a[d:d+1]} {b[d:d+1]}'))
m = max((abs(x[0] - y[0]) for x, y in zip(a, b)), default=0)
print(f'  largest difference in the time of the game: {m * 1e9:.0f} ns')
