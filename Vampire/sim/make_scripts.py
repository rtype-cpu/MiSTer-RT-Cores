#!/usr/bin/env python3
"""Writes the input scripts of the comparison runs into scripts/ and the list of runs, runs.txt."""
import os, random
D = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'scripts'); os.makedirs(D, exist_ok=True)
R, L, DN, U, B1, B2, S1, S2, C1, C2 = (1 << i for i in range(10))
runs = []
def write(name, frames, every, o):
    with open(f'{D}/{name}.txt', 'w') as f: f.write(''.join('%d %s %d\n' % x for x in sorted(o, key=lambda x: x[0])))
    runs.append(f'{name} {frames} {every}')
def play(name, seed, start, frames, dsw1, dsw2, begin, coins=2):
    random.seed(seed); o = [(0, 'dsw1', dsw1), (0, 'dsw2', dsw2)]; t = start
    for i in range(coins): o += [(t, 'joy1', C2 if i & 1 else C1), (t + 6, 'joy1', 0)]; t += 20
    o += [(t + 60, 'joy1', begin), (t + 68, 'joy1', 0)]; t += 90
    while t < frames:
        for j in ('joy1', 'joy2'):
            v = random.choice([R, L, DN, U]) | (random.choice([B1, B2]) if random.random() < .3 else 0); o.append((t, j, v))
        t += random.randint(8, 50)
    write(name, frames, 60, o)
write('demo', 3600, 60, [])
play('play1', 1, 320, 3000, 0xE0, 0x7F, S1)
play('play2', 2, 320, 6000, 0xE0, 0x7E, S2)            # table cabinet, two players
play('play2up', 3, 320, 3600, 0xE0, 0x7F, S2)          # upright, two players
# coins of 0.1, 0.5 and 2 s in both slots
o = []; t = 320
for c in (C1, C2):
    for n in (6, 30, 120): o += [(t, 'joy1', c), (t + n, 'joy1', 0)]; t += n + 40
write('coins', t + 40, 20, o)
def dip(name, a, b):
    o = [(0, 'dsw1', a), (0, 'dsw2', b)]; t = 320
    for c in (C1, C2):
        for i in range(4): o += [(t, 'joy1', c), (t + 6, 'joy1', 0)]; t += 16
    o += [(t + 20, 'joy1', S1), (t + 28, 'joy1', 0), (t + 80, 'joy1', R), (t + 160, 'joy1', L | B1), (t + 240, 'joy1', 0)]
    write(name, 780, 20, o)
for a in (0xE0, 0xE1, 0xE2, 0xE3, 0xE4, 0xE8, 0xEC, 0xF0, 0xC0, 0xA0, 0x60): dip(f'a{a:02X}', a, 0x7F)
for b in (0x7E, 0x7D, 0x7B, 0x77, 0x6F, 0x5F, 0x3F, 0xFF): dip(f'b{b:02X}', 0xE0, b)
# switches that need longer play. The score is changed to just below 10000 or 20000, in MAME and the core alike
def long(name, a, frames, o2):
    o = [(0, 'dsw1', a), (0, 'dsw2', 0x7F), (320, 'joy1', C1), (326, 'joy1', 0), (420, 'joy1', S1), (428, 'joy1', 0)] + o2
    write(name, frames, 20, o)
base = [(int(f), k, int(v)) for f, k, v in (l.split() for l in open(f'{D}/play1.txt')) if int(f) >= 450]
def score(f, d): return [(f, f'p{0x20F6 + i:04X}', v) for i, v in enumerate(d)]
for a in (0xE0, 0xC0):
    long(f'bonus1{a:02X}', a, 1800, base + score(1000, (0, 0, 9, 9, 0, 0)))
    long(f'bonus2{a:02X}', a, 1800, base + score(1000, (0, 1, 9, 9, 0, 0)))
for a in (0xE0, 0xA0): long(f'time{a:02X}', a, 2000, [(1570, 'p2022', 45), (1640, 'p2022', 58)])   # the night's clock, seconds
play('long2', 7, 320, 10800, 0xE0, 0x7E, S2)
# each coin button held for 1 to 120 frames
o = []; t = 320
for c in (C1, C2):
    for n in (1, 2, 3, 4, 6, 12, 30, 60, 120): o += [(t, 'joy1', c), (t + n, 'joy1', 0)]; t += n + 40
write("coins2", t + 40, 10, o)
open(f'{D}/runs.txt', 'w').write('\n'.join(runs) + '\n')
