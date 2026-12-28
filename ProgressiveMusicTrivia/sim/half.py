#!/usr/bin/env python3
"""half.py <out> <out with Flip Screen>: is every picture the other one turned by half a turn? Pictures that change while they are drawn are counted apart"""
import gzip, sys
import numpy as np
a, b = (gzip.open(d + '/pix.gz') for d in sys.argv[1:3]); P = 288 * 224; n = eq = mv = 0; bad = []
moved = [int(l.split()[3]) for l in open(sys.argv[1] + '/log.txt') if l[0] == 'F']
same = [[l for l in open(d + '/log.txt') if l[0] == 'm'] for d in sys.argv[1:3]]
while True:
    x, y = a.read(P), b.read(P)
    if len(x) < P or len(y) < P: break
    e = np.array_equal(np.frombuffer(x, np.uint8)[::-1], np.frombuffer(y, np.uint8))
    if e: eq += 1
    elif any(moved[n:n + 3]): mv += 1
    else: bad.append(n)
    n += 1
print(f'{n} pictures, {eq} are exact half turns, {mv} of the others change while they are drawn, rest {bad[:10]}; writes the same: {same[0] == same[1]}')
