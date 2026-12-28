#!/usr/bin/env python3
"""mkscript.py <play|two|flip|long> <frames>: writes sim/scripts/<name>.txt, coins, start
buttons and a player who walks about and shoots. two = two players, table cabinet,
flip = play with the Flip Screen switch on.
long = one player for many games: coins and Start again and again.
mkscript.py dips: short runs for all switches."""
import random, sys, os
def save(name, o):
    p = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'scripts', f'{name}.txt')
    open(p, 'w').write(''.join(f'{a} {b} 0x{c:02X}\n' for a, b, c in sorted(o, key=lambda x: x[0])))
if sys.argv[1] == 'dips':       # 8 runs with every value of every switch, coins in both slots, then the test menu
    for k in range(8):
        o = [(0, 'dsw1', (k & 1) | 2 | (~k >> 1 & 1) << 2 | k << 3 | (k & 3) << 6), (0, 'dsw2', (k & 3) * 0x15 ^ (k & 4) * 0x05 ^ (k >> 1 & 1) << 6 ^ 0x40 | (k & 1) << 7)]
        for i in range(5): o += [(230 + 12 * i, 'coin', 1), (232 + 12 * i, 'coin', 0)]
        for i in range(3): o += [(290 + 12 * i, 'coin', 2), (292 + 12 * i, 'coin', 0)]
        for f in (400, 440): o += [(f, 'start', 0xDF), (f + 10, 'start', 0xCF)]
        for f, v in (480, 0xFB), (500, 0xEF), (540, 0xEF), (580, 0xEF): o += [(f, 'p1', v), (f + 8, 'p1', 0xFF)]
        save(f'dip{k}', o)
    save('service', [(0, 'dsw1', 0xFC), (0, 'dsw2', 0x7F)] + [(200 + 40 * i, 'p1', v) for i, v in enumerate((0xFE, 0xFF, 0xFD, 0xFF, 0xEF, 0xFF, 0xDF, 0xFF))])
    save('quiet', [(0, 'dsw1', 0xFE), (0, 'dsw2', 0xFF)]); sys.exit()
kind, last = sys.argv[1], int(sys.argv[2]); random.seed(5)
o = [(0, 'dsw1', {'two': 0xFF, 'flip': 0xFA}.get(kind, 0xFE)), (0, 'dsw2', 0x5F if kind == 'two' else 0x7F)]     # two: 1 life
for i in range(3): o += [(240 + 30 * i, 'coin', 1), (242 + 30 * i, 'coin', 0)]
if kind == 'long':          # odd steps, so that they come at every moment of the game
    for f in range(1000, last, 1511): o += [(f, 'coin', 1), (f + 2, 'coin', 0)]
    for f in range(700, last, 307): o += [(f, 'start', 0xDF), (f + 10, 'start', 0xCF)]
o += [(400, 'start', 0xEF if kind == 'two' else 0xDF), (410, 'start', 0xCF)]
f = 500
while f < last:
    d = random.choice([1, 2, 4, 8, 1, 2, 4, 8, 5, 6, 9, 10]); e = f + random.randint(15, 60)
    while f < e:
        b = random.choice([0, 0x10, 0x10, 0x20])
        for p in ('p1', 'p2') if kind == 'two' else ('p1',): o.append((f, p, 0xFF ^ d ^ b))
        f += random.randint(4, 12)
save(kind, o)
