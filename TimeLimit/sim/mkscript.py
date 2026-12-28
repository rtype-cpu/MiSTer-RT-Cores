#!/usr/bin/env python3
"""mkscript.py <timelimt|progress> <play|two> <frames>: writes sim/scripts/<run>_<set>.txt,
coins, start buttons and a player who walks about and shoots. two = two players, table cabinet."""
import random, sys, os
g, kind, last = sys.argv[1], sys.argv[2], int(sys.argv[3]); random.seed(g + kind)
o = [(0, 'dsw', 0x41 if kind == 'two' else 0x01)]
for i in range(2 if kind == 'two' else 1): o += [(300 + 40 * i, 'sys', 2), (312 + 40 * i, 'sys', 3)]
o += [(420, 'sys', 0x0b if kind == 'two' else 7), (436, 'sys', 3)]
f = 560
while f < last:
    d = random.choice([1, 2, 4, 8, 1, 2, 4, 8] + ([5, 6, 9, 10] if g == 'progress' else [])); n = random.randint(20, 90)
    if kind == 'two': n = random.randint(60, 200); d = random.choice([1, 2])      # careless, to lose lives soon
    e = f + n; o.append((f, 'joy', d))
    while f + 24 < e:
        b = random.choice([0x10, 0x20, 0x80, 0x90] if g == 'progress' else [0x10]); f += random.randint(8, 24)
        o += [(f, 'joy', d | b), (f + 7, 'joy', d)]
        f += 8
    f = max(f, e)
p = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'scripts', f'{kind}_{g}.txt')
open(p, 'w').write(''.join(f'{a} {b} 0x{c:02X}\n' for a, b, c in o))
