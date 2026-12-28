#!/usr/bin/env python3
"""compare_pause.py <run> <the same run with pauses=>: memory at the end of every saved picture, and all
writes to sound chips, latches and sound code with their times. The time in the pauses is not counted."""
import glob, sys
a, b = sys.argv[1:3]; n = same = pic = 0; bad = []
for f in sorted(glob.glob(a + '_*.ram')):
    try: y = open(b + f[len(a):], 'rb').read(); q = open(b + f[len(a):-3] + 'rgb', 'rb').read()
    except FileNotFoundError: continue
    n += 1; e = open(f, 'rb').read() == y; same += e; pic += open(f[:-3] + 'rgb', 'rb').read() == q
    if not e: bad.append(f[-9:-4])
print(f'{same} of {n} memory copies and {pic} of {n} pictures equal', bad[:8])
x, y = ([l.split(' ', 1) for l in open(p + '.log').read().split('\n')[:-1]] for p in (a, b)); m = min(len(x), len(y))
k = next((i for i in range(m) if x[i][1] != y[i][1]), m)
print(f'first {k} of {m} writes equal, at most {1e6 * max(abs(float(x[i][0]) - float(y[i][0])) for i in range(k)):.0f} microseconds apart')
