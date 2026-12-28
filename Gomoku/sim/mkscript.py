#!/usr/bin/env python3
"""Writes sim/scripts/*.txt, the inputs of the test runs."""
import os, random
D = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'scripts'); os.makedirs(D, exist_ok=True)
RIGHT, LEFT, DOWN, UP, STONE, S1, S2, COIN1, COIN2, SERVICE = (1 << i for i in range(10))
def put(n, o): open(os.path.join(D, n + '.txt'), 'w').write(''.join(f'{a + T if a else 0} {b} 0x{c:X}\n' for a, b, c in sorted(o, key=lambda t: t[0])))
def tap(f, k, n=6, joy='joy1'): return [(f, joy, k), (f + n, joy, 0)]
def player(joy, start, last, seed):
    random.seed(seed); f = start; o = []
    while f < last:
        for _ in range(random.randint(1, 4)):
            n = random.randint(4, 40); o += tap(f, random.choice([LEFT, RIGHT, UP, DOWN]), n, joy); f += n + random.randint(3, 12)
        o += tap(f, STONE, random.randint(4, 12), joy); f += random.randint(15, 60)
    return o
N = 5400
T = 500      # the power-on test takes 8 seconds
UPR, TABLE = 0x1000, 0
put('demo', [(0, 'dsw', UPR)])
put('play', [(0, 'dsw', UPR)] + tap(300, COIN1) + tap(420, S1) + player('joy1', 600, N, 1))
put('two', [(0, 'dsw', TABLE)] + tap(300, COIN1) + tap(340, COIN2) + tap(420, S2) + tap(700, S1) + player('joy1', 900, 8600, 2) + player('joy2', 907, 8600, 3))
put('versus', [(0, 'dsw', TABLE)] + tap(300, COIN1) + tap(340, COIN1) + tap(420, S2) + tap(700, S2) + player('joy1', 900, N, 4) + player('joy2', 907, N, 5))
put('twoup', [(0, 'dsw', UPR)] + tap(300, COIN1) + tap(340, COIN1) + tap(420, S2) + player('joy1', 900, N, 6))
coins = [(0, 'dsw', UPR)]; f = 300
for k in (COIN1, COIN2, SERVICE):
    for n in (6, 30, 120): coins += tap(f, k, n); f += n + 40
put('coins', coins)
# every value of every switch: 3 coins in each slot, start, some moves, a lost game
for v in [0x02, 0x04, 0x06, 0x08, 0x10, 0x20, 0x30, 0x40, 0x80, 0xC0, 0xFE]:
    o = [(0, 'dsw', UPR | v)]
    for i in range(3): o += tap(300 + 30 * i, COIN1) + tap(390 + 30 * i, COIN2)
    put('dsw%02X' % v, o + tap(520, S1) + player('joy1', 700, 2400, v))
put('service', [(0, 'dsw', UPR | 1)])
put('service_on', [(0, 'dsw', UPR), (100, 'dsw', UPR | 1), (900, 'dsw', UPR)] + tap(600, S1) + tap(700, UP) + tap(800, COIN1))

# nobody moves: the clock runs out and the machine counts aloud
put('count', [(0, 'dsw', UPR)] + tap(300, COIN1) + tap(420, S1))
