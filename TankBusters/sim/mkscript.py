#!/usr/bin/env python3
"""mkscript.py <play|two|table|coins|dipXX> <frames> [seed]: writes sim/scripts/<run>.txt with coins, start
buttons and a player who drives about and shoots. two = two players take turns, table = the same
with the picture turned for player 2 (sim only, MAME has no table wiring), dipXX = other switches."""
import random, sys, os
kind, last = sys.argv[1], int(sys.argv[2]); random.seed(sys.argv[3] if len(sys.argv) > 3 else kind)
two = kind in ('two', 'table'); o = []
dsw = int(kind[3:], 16) if kind.startswith('dip') else 0xe8 if two else 0x6b            # one tank each, very hard
o += [(0, 'dsw', dsw), (0, 'joy', 0xbf if kind == 'table' else 0xff)]
def press(f, port, v, n=8): o.extend([(f, port, 0xff & ~v), (f + n, port, 0xff)])
if kind == 'coins':          # more than 99 credits, both slots, then start
    f = 100
    for i in range(130): press(f, 'sys', 2 if i % 3 else 1, 5); f += 11
    press(f + 40, 'sys', 0x10)
    f += 200
else:
    s0 = 1800 if kind.startswith('dip') else 0             # the switches are seen in the demo too
    for i in range(4 if dsw & 0x20 == 0 else 2): press(s0 + 200 + 30 * i, 'sys', 1)
    press(s0 + 340, 'sys', 0x20 if two else 0x10); f = s0 + 480
base = 0xbf if kind == 'table' else 0xff
while f < last:
    d = random.choice([1, 2, 4, 8, 1, 2, 4, 8, 5, 6, 9, 10]); n = random.randint(30, 140); e = f + n
    ports = ('joy', 'joy2') if kind == 'table' else ('joy',)
    for p in ports: o.append((f, p, (base if p == 'joy' else 0xff) & ~d))
    while f + 24 < e:
        f += random.randint(8, 24); b = random.choice([0x10, 0x10, 0x10, 0x20])
        for p in ports: m = base if p == 'joy' else 0xff; o += [(f, p, m & ~(d | b)), (f + 6, p, m & ~d)]
        f += 7
    f = max(f, e)
p = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'scripts', kind + '.txt'); os.makedirs(os.path.dirname(p), exist_ok=True)
open(p, 'w').write(''.join(f'{a} {b} 0x{c:02X}\n' for a, b, c in o))
