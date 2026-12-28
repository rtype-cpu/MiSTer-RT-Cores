#!/usr/bin/env python3
# make_play.py <players> <frames> [seed] [dsw port:mask:value ...]: a random but repeatable game for play.lua and tb0
import random, sys
pl, n = int(sys.argv[1]), int(sys.argv[2]); r = random.Random(int(sys.argv[3]) if len(sys.argv) > 3 else 1)
for d in sys.argv[4:]:
    p, m, v = d.split(':'); print(0, v, p, m)
t = 400
while t < n:
    for i in range(pl): print(t + i * 30, t + i * 30 + 3, 'IN0', '08')
    s = t + pl * 30 + 60
    print(s, s + 6, 'IN0', '02' if pl == 2 else '01')
    e = t + 5000; x = s + 30
    while x < min(e, n):
        d = r.randrange(10, 60); w = r.choice([(4, 2), (0x10, 8), None])
        if w: print(x, x + d, 'IN1', '%02x' % w[0]); print(x, x + d, 'IN1', '%02x' % w[1])
        if r.random() < .2: print(x, x + d // 2, 'IN1', '40'); print(x, x + d // 2, 'IN1', '20')
        x += d
    x = s + 30
    while x < min(e, n): print(x, x + 5, 'IN0', '20'); print(x, x + 5, 'IN0', '10'); x += r.randrange(10, 26)
    t = e
