#!/usr/bin/env python3
"""mkscript.py: writes the scripts for tb and cap.lua into sim/scripts
  play, two     coins, start and a careless player; two = two players at a table cabinet
  race<n>       a player who hammers the run buttons, endless lives, to reach later stages
  dip0-dip7     together every value of every switch
  long1-long3   10 minutes: coins in both slots and a new game whenever one ends (long3 with two players)
  coins         110 coins in a row"""
import os, random
D = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'scripts')
def write(name, o): open(os.path.join(D, name + '.txt'), 'w').write(''.join(f'{a} {b} 0x{c:02X}\n' for a, b, c in o))
def coin(f, v): return [(f, 'sys', v), (f + 6, 'sys', 0)]
def careless(kind, last):
    random.seed(kind); two = kind == 'two'
    o = [(0, 'dsw1', 0x48 if two else 0x09)]
    for i in range(2 if two else 1): o += [(300 + 40 * i, 'sys', 1), (312 + 40 * i, 'sys', 0)]
    o += [(420, 'sys', 0x20 if two else 0x10), (436, 'sys', 0)]
    f = 560
    while f < last:
        d = random.choice([0, 1, 2, 4, 8, 5, 6, 9, 10]); n = random.randint(20, 90); e = f + n; o.append((f, 'joy', d))
        while f + 24 < e:
            b = random.choice([0x10, 0x10, 0x20, 0x40]); f += random.randint(8, 24)
            o += [(f, 'joy', d | b), (f + 7, 'joy', d)]; f += 8
        f = max(f, e)
    write(kind, o)
def race(seed, last):
    random.seed(seed); o = [(0, 'dsw1', 0x0B)] + coin(300, 1) + coin(420, 0x10); d = 0; k = 0
    for f in range(560, last, 3):
        k += 1
        if random.random() < 0.08: d = random.choice([0, 0, 4, 1, 2, 5, 6])
        o.append((f, 'joy', d | (0x20 if random.random() < 0.05 else (0x10, 0, 0x40, 0)[k & 3])))
    write(f'race{seed}', o)
def endless(seed, last):
    random.seed(100 + seed); o = [(0, 'dsw1', 0x09)]; d = 0; k = 0
    for f in range(300, last, 1200): o += coin(f, 1 + (f // 1200 & 1)) + coin(f + 60, 1)
    for f in range(480, last, 300): o += coin(f, 0x20 if seed == 3 and f % 600 == 480 else 0x10)
    for f in range(560, last, 3):
        k += 1
        if random.random() < 0.08: d = random.choice([0, 0, 4, 1, 2, 5, 6])
        o.append((f, 'joy', d | (0x20 if random.random() < 0.05 else (0x10, 0, 0x40, 0)[k & 3])))
    write(f'long{seed}', o)
if __name__ == '__main__':
    os.makedirs(D, exist_ok=True)
    careless('play', 7200); careless('two', 7200)
    for s in range(1, 9): race(s, 12000)
    for i in range(8):
        o = [(0, 'dsw1', i & 3 | ((i + 1) & 3) << 2 | (i & 1) << 6), (0, 'dsw2', i | (7 - i) << 3 | (i >> 1 & 1) << 7)]
        for c in range(6): o += coin(200 + 14 * c, 1) + coin(300 + 14 * c, 2)
        o += coin(395, 4) + coin(430, 0x10) + [(600, 'joy', 0x10), (606, 'joy', 0x40), (612, 'joy', 0x02), (700, 'dsw2', 0x40 | i | (7 - i) << 3 | (i >> 1 & 1) << 7), (730, 'dsw2', i | (7 - i) << 3 | (i >> 1 & 1) << 7)]
        write(f'dip{i}', o)
    for s in range(1, 4): endless(s, 36100)
    write('coins', [x for c in range(110) for x in coin(200 + 14 * c, 1)])
