#!/usr/bin/env python3
"""Is the picture with the Flip Screen switch on the one without it, turned by 180 degrees?

    compare_flip.py <run prefix> <run prefix with the other switch position>

Pictures of the two runs with the same number are compared. The crow is compared by its position, the
rest pixel by pixel outside the crow's 16 x 32 pixels. The balls themselves can't be turned by the board, so
pictures that differ only inside the 8 x 8 pixels of a ball are counted on their own."""
import collections, gzip, sys
import numpy as np
S, P = 2066, 256 * 224 * 3
f = [gzip.open(p + e) for p in sys.argv[1:3] for e in ('.state.gz', '.rgb.gz')]
n = other = used = exact = rest = ball = 0; crow = collections.Counter(); bad = []; view = [0, 0]

def place(s):
    x, y = s[2052], s[2053]
    return (x + 5, y - 15) if s[2058] & 1 else (244 - x, 240 - y)
def shown(s, x, y): return x < 256 and x > -16 and y < 240 and y > -16 and s[2056] >> 4
while True:
    d = [g.read(k) for g, k in zip(f, (S, P, S, P))]
    if len(d[3]) < P: break
    n += 1
    if d[0][2064] or d[2][2064] or d[0][2065] == d[2][2065]: continue
    if d[0][:2048] != d[2][:2048] or any(d[0][2048 + i] + d[2][2048 + i] & 255 != 8 for i in range(4)): other += 1; continue
    used += 1
    a = np.frombuffer(d[1], np.uint8).reshape(224, 256, 3)
    b = np.frombuffer(d[3], np.uint8).reshape(224, 256, 3)[::-1, ::-1]
    diff = (a != b).any(-1)
    if not diff.any(): exact += 1; rest += 1; continue
    (x, y), (u, v) = place(d[0]), place(d[2])
    u, v = 256 - 16 - u, 256 - 32 - v                  # turned back
    crow[(u - x, v - y)] += 1
    m = diff.copy()
    for i, j in ((x, y), (u, v)): m[max(j - 16, 0):max(j + 16, 0), max(i, 0):max(i + 16, 0)] = False
    if m.any():
        for i, j in ((256 - d[0][2048], 256 - d[0][2049]), (256 - d[0][2050], 256 - d[0][2051])):
            m[max(j - 16, 0):max(j - 8, 0), max(i, 0):max(i + 8, 0)] = False
        if not m.any(): ball += 1
        elif len(bad) < 4: bad.append('picture %d: %d pixels outside crow and balls' % (n - 1, m.sum()))
    else: rest += 1
print('%s and %s: %d of %d pictures compared (%d not: the program had other tiles or ball places, e.g. by a random number); %d exactly turned; without the crow %d, and %d more without the balls; crow off by (x, y): %s'
      % (sys.argv[1], sys.argv[2], used, n, other, exact, rest, ball, dict(crow)))
for t in bad: print('  ', t)
sys.exit(rest + ball != used)
