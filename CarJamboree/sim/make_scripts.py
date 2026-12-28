#!/usr/bin/env python3
"""Writes the inputs of the runs into scripts/ and prints their names. The memory test after
power-on takes 1733 frames and reads no input, so everything starts after it."""
import os, random
D = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'scripts'); os.makedirs(D, exist_ok=True)
names = []
def w(n, dsw, L): open(f'{D}/{n}_carjmbre.txt', 'w').write('\n'.join([f'0 dsw {dsw:#x}'] + L) + '\n'); names.append(n)
def press(f, port, v, n=8): return [f'{f} {port} {v}', f'{f + n} {port} 0']
COINS = press(1800, 'in1', 1) + press(1830, 'in1', 1) + press(1860, 'in1', 2) + press(1890, 'in1', 4)
def moves(end, seed, ports=('in1',), first=2020):
    """random driving: one direction at a time, the button now and then"""
    R = random.Random(seed); L = []; f = first
    while f < end:
        v = R.choice((16, 32, 64, 128)) | R.choice((0, 0, 8)); L += [f'{f} {p} {v}' for p in ports]; f += R.randint(6, 40)
    return L
one, two = press(1960, 'in2', 2), press(1960, 'in2', 4)
w('demo', 0x80, [])
w('play', 0x80, COINS + one + moves(5400, 1))
w('long1', 0x98, COINS + one + moves(9000, 2)); w('long2', 0x98, COINS + one + moves(9000, 3))
w('two', 0x00, COINS + two + moves(7800, 4, ('in1', 'in2')))
w('twoup', 0x80, COINS + two + moves(5400, 5))
# coins beyond the limit of the counter, then a start
w('coins', 0x80, [x for k in range(110) for x in press(1800 + 16 * k, 'in1', 1, 6)] + press(3600, 'in2', 2))
w('held', 0x80, press(1800, 'in1', 1, 400) + press(2300, 'in1', 4, 200))      # a coin switch that stays closed
for v in (0x81, 0x82, 0x83, 0x84, 0x88, 0x90, 0xA0, 0xC0):
    w(f'dsw{v:02X}', v, COINS + one + moves(3000 if v < 0x88 else 5400, 7))
# ten minutes: a coin and a start about every 15 seconds, so that a new game follows each one
def ten(seed, start):
    R = random.Random(seed); L = []; f = 1800
    while f < 36400: L += press(f, 'in1', R.choice((1, 1, 2, 4)), R.randint(3, 12)) + press(f + R.randint(40, 90), 'in2', start); f += R.randint(700, 1100)
    return L
def merge(a, b):  # the start buttons share a port with the stick of player 2
    v = {}; out = []; e = []
    for src, l in ((0, a), (1, b)):
        for x in l: f, p, q = x.split(); e.append((int(f), src, p, int(q)))
    for f, src, p, q in sorted(e): v[p, src] = q; out.append(f'{f} {p} {v.get((p, 0), 0) | v.get((p, 1), 0)}')
    return out
w('ten1', 0x80, merge(ten(11, 2), moves(36400, 11)))
w('ten2', 0x98, merge(ten(12, 2), moves(36400, 12)))
w('ten3', 0x00, merge(ten(13, 4), moves(36400, 13, ('in1', 'in2'))))
open(f'{D}/runs.list', 'w').write('\n'.join(names) + '\n'); print(' '.join(names))
