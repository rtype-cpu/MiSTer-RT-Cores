#!/usr/bin/env python3
"""mkscript.py: writes sim/scripts/two.txt, switch_00.txt ... switch_15.txt, credits.txt and free.txt

two       table cabinet, two players who drive at random and so crash soon
switch_n  coins in both slots, service coin, start and a short drive. Together the
          16 runs have every value of every switch
credits   coins until the counter is past 99, where the program shows a sign for the first digit
free      Free Play for both slots, with coins that shouldn't matter
coin_1, coin_2, service   held for 0.1, 0.5 and 2 seconds
long      more than 3 minutes of random driving, with a coin and Start again and again; for a run with
          the core's own timing, not compared with MAME
drive.txt and set.txt were found with sim/drive.lua and aren't written here."""
import os, random
D = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'scripts'); os.makedirs(D, exist_ok=True)
def write(name, lines):
    open(os.path.join(D, name + '.txt'), 'w').write(''.join(f'{f} {k} 0x{v:02X}\n' for f, k, v in sorted(lines, key=lambda t: t[0])))
def press(f, k, v, n=8): return [(f, k, v), (f + n, k, 0 if k != 'svc' else 1)]
def drive(r, f, end, ports=('p1',)):
    o = []
    while f < end:
        v = r.choice([0x10, 0x20, 0x40, 0x80]) | r.choice([0, 0, 0, 2, 4])
        o += [(f, p, v) for p in ports]; f += r.randint(15, 90)
    return o + [(end, p, 0) for p in ports]

r = random.Random(3)
write('two', [(0, 'dsw1', 0)] + press(300, 'p1', 1) + press(340, 'p1', 1) + press(420, 'p2', 8, 12) + drive(r, 720, 3600, ('p1', 'p2')))

for i in range(16):
    r = random.Random(100 + i)
    dsw0 = i | (15 - i) << 4                                          # every value of both coin switches
    dsw1 = (i & 3) | (i >> 2 & 1) << 2 | (i & 7) << 3 | (i >> 3) << 6 | ((i ^ i >> 3) & 1) << 7
    dsw2 = (i & 7) | ((i * 3 + 1) & 7) << 3 | (i >> 1 & 3) << 6
    o = [(0, 'dsw0', dsw0), (0, 'dsw1', dsw1), (0, 'dsw2', dsw2)]
    for n in range(4): o += press(290 + 24 * n, 'p1', 1)
    for n in range(4): o += press(302 + 24 * n, 'p2', 1)
    o += press(400, 'svc', 0) + press(450, 'p2' if i & 1 else 'p1', 8, 12)
    write(f'switch_{i:02d}', o + drive(r, 740, 900))

o = [(0, 'dsw0', 0x66)]                                               # 1 coin 7 credits
for n in range(18): o += press(290 + 16 * n, 'p1' if n & 1 else 'p2', 1, 7)
write('credits', o)
o = [(0, 'dsw0', 0xff)]
for n in range(6): o += press(290 + 16 * n, 'p1' if n & 1 else 'p2', 1, 7)
write('free', o + press(480, 'p1', 8, 12) + drive(random.Random(7), 760, 1000))
for k, port, on in (('coin_1', 'p1', 1), ('coin_2', 'p2', 1), ('service', 'svc', 0)):
    write(k, press(300, port, on, 6) + press(360, port, on, 30) + press(440, port, on, 120))
r = random.Random(11); o = [(0, 'dsw1', 6)] + press(300, 'p1', 1) + press(420, 'p1', 8, 12); f = 720     # 5 taxis
while f < 12000:                                                      # let go, coin, Start, and on
    o += drive(r, f, f + 500) + press(f + 510, 'p1', 1) + press(f + 540, 'p1', 8, 12); f += 600
write('long', o)
