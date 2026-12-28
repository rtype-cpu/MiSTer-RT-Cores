#!/usr/bin/env python3
"""mkplay.py : writes the input scripts in play/ ("frame port value", low = pressed)"""
import random
def coin(f, n=6): return [(f, 'sys', 0xfe), (f + n, 'sys', 0xff)]
def start(f, p=1): return [(f, 'sys', 0xff ^ (2 * p)), (f + 8, 'sys', 0xff)]
def moves(a, b, seed, step=(8, 40)):
    r = random.Random(seed); f, o = a, []
    while f < b:
        n = r.randint(*step); o.append((f, 'p1', 0xff ^ r.choice([4, 8, 0x10, 0x10, 0x20, 0]))); 
        o.append((f + 1, 'sys', 0xff ^ r.choice([0, 8]))); f += n
    return o + [(b, 'p1', 0xff), (b + 1, 'sys', 0xff)]
def save(n, ev): open(f'play/{n}.txt', 'w').write(''.join(f'{f} {p} {v}\n' for f, p, v in sorted(ev, key=lambda x: x[0])))
save('one', coin(400) + start(500) + moves(700, 20000, 1))
save('one2', coin(400) + start(500) + moves(700, 20000, 7, (20, 90)))
save('two', coin(400) + coin(440) + start(540, 2) + moves(700, 20000, 3))
save('coins', coin(400, 6) + coin(500, 30) + coin(620, 120) + coin(800, 6) + coin(830, 6) + coin(860, 6) + start(1000))
save('dips', coin(300) + coin(330) + coin(360) + start(420) + moves(480, 20000, 5))

# 5 minutes: a coin and a start come back again and again, so that play goes on after every game over
def long(seed):
    ev = []
    for l, w in ((coin, 0), (start, 60)):
        for k in range(20): ev += l(400 + k * 900 + w, *( () if l is coin else (2 if k % 4 == 3 else 1,)))
    m = [e for e in moves(520, 18000, seed) if not any(-2 <= e[0] - (400 + k * 900) <= 72 for k in range(20))]
    return ev + m
save('long', long(11))

# the input list of PLAN.txt, 60 pictures per second
def cab():
    s = lambda t: int(t * 60)
    ev = coin(s(33), 6) + coin(s(35), 120) + start(s(39)) + [e for t in (54, 74, 94) for e in coin(s(t), 6) + start(s(t + 1))]
    k = 0
    for t in range(42, 110):
        if any(a <= t <= a + 2 for a in (54, 74, 94)): continue
        d = [0x10, 0x10, 4, 0x10, 0x10, 8][k % 6]; k += 1
        ev += [(s(t), 'p1', 0xff ^ d), (s(t + 0.5), 'p1', 0xff)]
        if k % 3 == 0: ev += [(s(t + 0.6), 'sys', 0xf7), (s(t + 0.7), 'sys', 0xff)]
    return ev
save('cab', cab())
