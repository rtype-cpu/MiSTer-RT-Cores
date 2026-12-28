#!/usr/bin/env python3
"""mkscript.py <play|two|tour> <frames> [seed]: writes sim/scripts/<run>.txt, coins,
start buttons and a rider who mostly speeds, jumps, takes the up and down turns
and brakes at random. two = two players, table cabinet. tour = "No Hit" switch on,
to see more of the game."""
import os, random, sys
kind, last = sys.argv[1], int(sys.argv[2]); seed = sys.argv[3] if len(sys.argv) > 3 else "0"; random.seed(kind + seed)
LEFT, RIGHT, DOWN, UP, FAST, JUMP = 1, 2, 4, 8, 16, 32
o = [(0, "dsw", {"play": 0x01, "two": 0x41, "tour": 0x81}[kind])]
for i in range(2 if kind == "two" else 1): o += [(400 + 40 * i, "sys", 2), (412 + 40 * i, "sys", 3)]
o += [(500, "sys", 0x0b if kind == "two" else 7), (516, "sys", 3)]
f = 700
while f < last:
    d = random.choices([LEFT, UP, DOWN, RIGHT, 0], [10, 5, 5, 1, 1])[0]; fast = FAST if random.random() < 0.6 else 0
    e = f + random.randint(20, 100); o.append((f, "joy", d | fast))
    while f + 30 < e:
        f += random.randint(12, 40); o += [(f, "joy", d | JUMP), (f + 6, "joy", d | fast)]; f += 8
    f = max(f, e)
d = os.path.join(os.path.dirname(os.path.abspath(__file__)), "scripts"); os.makedirs(d, exist_ok=True)
open(os.path.join(d, kind + ".txt"), "w").write("".join(f"{a} {b} 0x{c:02X}\n" for a, b, c in o))
