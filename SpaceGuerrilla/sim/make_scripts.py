#!/usr/bin/env python3
"""make_scripts.py <folder>: writes the inputs of every run as <folder>/<run>/script.txt and a list
runs.txt with "name frames". Lines of a script are "frame port value", the ports are those the
program reads: 9800 switches, 9801 coin 01, fire 04, 9802 fire 2 04, start 08 and 10,
9805 left 01, right 02, 9806 the same for player 2. m70B7 and so on is a byte of the work RAM."""
import os, random, sys
D = sys.argv[1]; runs = []
def w(name, frames, dsw, L):
    os.makedirs(f'{D}/{name}', exist_ok=True)
    L = [f'0 9800 {dsw:#x}'] + [f'{f} {p} {v}' for f, p, v in sorted(L, key=lambda x: x[0])]
    open(f'{D}/{name}/script.txt', 'w').write('\n'.join(L) + '\n'); runs.append(f'{name} {frames}')
def press(f, port, v, n=8): return [(f, port, v), (f + n, port, 0)]
def coins(n, first=60, gap=30): return [x for i in range(n) for x in press(first + i * gap, '9801', 1)]
def play(first, end, seed, two=False):
    """moves left and right at random and fires often; both players' controls when two"""
    R = random.Random(seed); L = []; f = first
    while f < end:
        v = R.choice((0, 1, 2, 1, 2)); L += [(f, p, v) for p in (('9805', '9806') if two else ('9805',))]; f += R.randint(8, 60)
    f = first
    while f < end:
        L += press(f, '9801', 4, 6) + (press(f, '9802', 4, 6) if two else []); f += R.randint(10, 34)
    return L
# the score (70B6-70B8, two digits each) is put just below 10000, 30000, 40000 and 50000, so that the extra
# life and the high score signal come at the value of the switches
# (these runs hit aliens at the frames 607, 652, 1212 and 1499)
SCORES = [x for f, s in ((560, 0x00), (620, 0x02), (1000, 0x03), (1400, 0x04)) for x in ((f, 'm70B6', s), (f, 'm70B7', 0x99), (f, 'm70B8', 0x90))]
START1, START2 = press(180, '9802', 8), press(180, '9802', 16)

w('demo', 3000, 0, [])
w('play', 5400, 0x0c, coins(1) + START1 + play(240, 5400, 1))
# a long game with the lives (70B4) topped up, to reach the dive bomb after 176 s
w('late', 11400, 0x0c, coins(1) + START1 + [x for x in play(240, 30000, 204) if x[0] < 11400] + [(f, 'm70B4', 5) for f in range(600, 11400, 120)])
w('two', 9000, 0, coins(2) + START2 + play(240, 9000, 3, True))
w('coins', 2400, 0, coins(105, 60, 16) + press(1900, '9802', 16) + play(1960, 2400, 4))
w('inputs', 1500, 0, coins(2) + press(180, '9802', 16) + press(300, '9805', 1, 60) + press(400, '9805', 2, 60) +
  press(500, '9801', 4, 60) + press(600, '9806', 1, 60) + press(700, '9806', 2, 60) + press(800, '9802', 4, 60) +
  press(900, '9801', 1, 60) + press(1000, '9802', 8, 60) + press(1100, '9802', 16, 60))
for v in (0x01, 0x02, 0x04, 0x08, 0x0c, 0x10, 0x20, 0x30, 0x40, 0x80, 0xc0):
    w(f'dsw{v:02X}', 3000 if v == 2 else 1800, v, coins(2) + START1 + play(240, 3000, 7) + (SCORES if v >= 16 else []))
w('dsw00', 3000, 0, coins(2) + START1 + play(240, 3000, 7) + SCORES)
w('dswFF', 1800, 0xff, coins(4) + START1 + play(240, 3000, 7) + SCORES)
open(D + '/runs.txt', 'w').write('\n'.join(runs) + '\n'); print(len(runs), 'runs')
