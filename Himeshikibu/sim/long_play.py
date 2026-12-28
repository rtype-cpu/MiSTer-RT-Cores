#!/usr/bin/env python3
"""long_play.py <set> <pictures> [seed]: a script for tb and cap.lua with coins and play all the way.
Both pads move and shoot at random, a coin comes every 5 to 10 seconds, a start button every 3 to 8."""
import random, sys
name, last, seed = sys.argv[1], int(sys.argv[2]), int(sys.argv[3]) if len(sys.argv) > 3 else 1
r = random.Random(seed); ev = []
for pad in ('p1', 'p2'):
    n = 600
    while n < last:
        x = r.choice((0, 0, 1, 2, 4, 8, 5, 6, 9, 10, 1, 2)) | r.choice((0x10, 0x10, 0x20, 0x40, 0x30, 0))
        ev.append((n, pad, 0xff ^ x)); n += r.randint(5, 26); ev.append((n, pad, 0xff)); n += r.randint(2, 8)
n = 300                                         # coin and start share a port: never at the same time
while n < last:
    bit = r.choice((0x01, 0x01, 0x10, 0x08)); ev += [(n, 'sys', 0xff ^ bit), (n + 6, 'sys', 0xff)]
    n += 40; n += r.randint(120, 300)
    for _ in range(r.randint(1, 2)):
        ev += [(n, 'sys', 0xff ^ r.choice((0x20, 0x20, 0x20, 0x40))), (n + 10, 'sys', 0xff)]; n += r.randint(80, 200)
for e in sorted(ev): print('%d %s 0x%02X' % e)
