#!/usr/bin/env python3
"""Writes the input scripts. play.txt: two coins, start, then the dial, the stick
and the buttons in a fixed pattern, with a new game now and then. two.txt: six
coins and a two player game in which both players only press the buttons, so
that they lose and take turns. two_billiard.txt also picks 2 PLAYERS GAME with
the stick, which Perfect Billiard asks for. coins.txt: 110 coins and a start.
own.txt: as play.txt, but for 18000 frames (5 minutes), for runs without MAME.
dips.txt: six coins in both slots, then as play.txt. The _late files are for Free Kick and Counter Run,
which show their settings for the first 15 seconds."""
import os
def write(name, lines, ends=(('', 0), ('_late', 480))):
    for end, late in ends:
        with open(os.path.join(os.path.dirname(os.path.abspath(__file__)), name + end + '.txt'), 'w') as o:
            for f, k, v in sorted(lines, key=lambda t: t[0]): print(f + late, k, hex(v), file=o)
L = []
def press(f, bits, n=6): L.append((f, 'in0', 0xFF & ~bits)); L.append((f + n, 'in0', 0xFF))
for end, names in (18000, ('own',)), (6000, ('play', 'long')):
    L = []
    for base in range(420, end, 1500):
        press(base, 0x80); press(base + 40, 0x80); press(base + 120, 0x40)
        for i in range(16):
            f = base + 220 + i * 72
            press(f, 0x03, 8); press(f + 20, (0x04, 0x10, 0x08, 0x20)[i % 4], 24)
    d = 0
    for f in range(560, end, 2):
        d += 3 if (f // 90) % 2 else -3
        L.append((f, 'dial', d & 0xFF))
    for n in names: write(n, L)
L = [l for l in L if l[1] != 'in0' or l[0] > 510]
for i in range(6):
    press(300 + i * 40, 0x80)
    L += [(320 + i * 40, 'in1', 0x7F), (326 + i * 40, 'in1', 0xFF)]
write('dips', L)
L = []
for i in range(6): press(420 + i * 40, 0x80)
L += [(700, 'in1', 0xBF), (706, 'in1', 0xFF)]
for f in range(800, 6000, 72): L += [(f, 'in0', 0xFC), (f, 'in1', 0xFC), (f + 8, 'in0', 0xFF), (f + 8, 'in1', 0xFF)]
write('two', L)
press(760, 0x08, 12); write('two', L, [('_billiard', 0)])
L = []
for i in range(110): press(420 + i * 12, 0x80)
press(1760, 0x40)
write('coins', L)
