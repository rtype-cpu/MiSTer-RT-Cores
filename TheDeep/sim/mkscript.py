#!/usr/bin/env python3
"""mkscript.py <first picture> <last> <seed> [two]: a coin, a start and then stick and buttons by chance"""
import random, sys
first, last, seed = map(int, sys.argv[1:4]); two = 'two' in sys.argv; R = random.Random(seed)
f = first
for c in range(2 if two else 1): print(f, 'coins 5'); print(f + 6, 'coins 7'); f += 40
f += 60
for p in ('p1', 'p2') if two else ('p1',): print(f, p, '0x7f'); print(f + 8, p, '0xff'); f += 60 if p == 'p1' else 900
f += 60
while f < last:
    v = 0xff & ~R.choice([0, 4, 8, 4, 8, 1, 2]) & ~R.choice([0x10, 0x10, 0x20, 0x30, 0])
    for p in ('p1', 'p2') if two else ('p1',): print(f, p, hex(v))
    f += R.randint(4, 24)
