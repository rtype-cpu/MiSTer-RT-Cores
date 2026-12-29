#!/usr/bin/env python3
"""compare_pause.py <without pauses> <with pauses> last: pictures, memory and every event at the same time of the game?"""
import sys, itertools, numpy as np
A, B, n = sys.argv[1], sys.argv[2], int(sys.argv[3])
for e in 'rgb', 'ram':
    s = [open(f'{A}/f_{i:05d}.{e}', 'rb').read() == open(f'{B}/f_{i:05d}.{e}', 'rb').read() for i in range(1, n + 1)]
    print(f'{e}: {sum(s)} of {n} equal' + ('' if all(s) else f', first other {s.index(False) + 1}'))
r = [{}, {}]
for k, d in enumerate((A, B)):
    for l in open(d + '/writes.log'):
        t = l.split(); r[k].setdefault(t[1], []).append((t[0], t[2]))
end = min(float(x['s0'][-1][0]) for x in r)
for q in sorted(set(r[0]) | set(r[1])):
    a, b = ([v for v in x.get(q, []) if float(v[0]) <= end - .05] for x in r)
    print(f'{q}: {len(a)} and {len(b)}, same value and time in {sum(x == y for x, y in zip(a, b))}')
a, b = (np.fromfile(d + '/f.s16', '<i2') for d in (A, B)); m = min(len(a), len(b)) - 100
print(f'sound samples: {int((a[:m] == b[:m]).sum())} of {m} equal')
