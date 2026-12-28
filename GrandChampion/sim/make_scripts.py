#!/usr/bin/env python3
"""Writes the input scripts for cap.lua and tb into scripts/: lines "frame port value".

Port 6: 80 coin A, 40 coin B (1 = coin, as on the board), 38 nothing pressed, 04 high gear."""
import os, random
from pad import ports
out = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'scripts'); os.makedirs(out, exist_ok=True)
IDLE, HIGH, COIN_A, COIN_B = 0x3b, 0x04, 0x80, 0x40
def write(name, lines): open(f'{out}/{name}.txt', 'w', newline='\n').write(''.join(f'{f} {p} {v:#04x}\n' for f, p, v in sorted(lines)))
def coin(at, which=COIN_A, gear=0): return [(at, 'in6', IDLE | which | gear), (at + 6, 'in6', IDLE | gear)]
def drive(first, last, seed):
    """Pedal down, second gear after a while, wheel to and fro."""
    r, l, w = random.Random(seed), [], 0
    l.append((first, 'accel', 0xff))
    f = first
    while f < last:
        turn, n = r.choice((-3, -2, -1, 0, 1, 2, 3)), r.randrange(6, 40)
        for i in range(n):
            w = (w + turn) & 255
            if turn: l.append((f + i, 'wheel', w))
        f += n
    for f in range(first + 200, last, 900): l += [(f, 'in6', IDLE | HIGH), (f + 700, 'in6', IDLE)]
    for f in range(first + 500, last, 700): l += [(f, 'accel', r.randrange(0, 200)), (f + 60, 'accel', 0xff)]
    return l
def once(l): return list({(f, p): (f, p, v) for f, p, v in l}.values())
write('demo', [])
write('play', once(coin(200) + coin(230) + drive(300, 7200, 1)))
write('play2', once(coin(200) + coin(230) + coin(260) + drive(330, 7200, 2)))
# Every value of every switch: n coins in A, n coins in B, start, drive. Coins: 1 coin for 1 to 8 plays, then 2 to 9 coins for 1 play.
def coins(first, n, which): return [x for i in range(n) for x in coin(first + 20 * i, which)]
for i in range(16):
    n = 1 if i < 8 else i - 6
    b = (i & 3) | (0 if i == 5 else 4) | (0 if i in (3, 12) else 0x10) | (i >> 2 & 1) << 5 | (i >> 3 & 1) << 6 | (i & 1) << 7
    write(f'dip{i:02d}', [(0, 'dswa', i | (15 - i if i in (3, 12) else i) << 4), (0, 'dswb', b)] + once(coins(200, n, COIN_A) + coins(400, n, COIN_B) + drive(620, 900, i)))
write('dip16', [(0, 'dswb', 0x5d)])                              # the RAM test
# With a pad. hold: every coin input for 0.1, 0.5 and 2 seconds, each must count once
def pad(name, presses, end): write(name, [(0, 'dswb', 0x55)] + ports(presses, end))
pad('hold', [(3 + 5 * i + (0, 1, 2.4)[j], (.1, .5, 2)[j], b) for i, b in enumerate(('coin', 'coinb', 'service')) for j in range(3)], 19)
# (the game starts by itself after a coin and takes one off). cab: two minutes for the test on the cabinet, with the tunnel and the fog
STEER = [x for i in range(24) for t in (22 + 4 * i,) for x in ((t, .2, 'right'), (t + .4, .2, 'left'))]
pad('cab', [(8, .1, 'coin'), (11, .5, 'coinb'), (14, 2, 'service'), (19, 101, 'gas'), (27, .1, 'shift')] + STEER, 120)
# cabp: the same with a pause of 3 seconds at 90 s
write('cabp', [(5454, 'pausefor', 182)] + [(int(f), p, int(v, 0)) for f, p, v in (l.split() for l in open(f'{out}/cab.txt'))])
# five: more than five minutes of play, a coin every 25 seconds
def five():
    r, p, t = random.Random(3), [], 20
    for i in range(12): p += [(5 + 25 * i, .1, 'coin'), (12 + 25 * i, 23, 'gas'), (20 + 25 * i, .1, 'shift')]
    while t < 302:
        n, b = r.choice((.1, .2, .3)), r.choice(('left', 'right'))
        p += [(t, n, b), (t + n + .25, n, 'left' if b == 'right' else 'right')]; t += 2 * n + r.uniform(.5, 2.5)
    return p
pad('five', five(), 303)
# MAME's own switch setting: after a reset by the watchdog (grchampa) MAME reads its own ports before cap.lua is there
write('mame', [(0, 'dswb', 0x42)] + coin(200) + coin(230))
# More coins than the 9 credits it counts, in both slots, then a start and one more coin
write('lock', [(0, 'dswb', 0x55)] + coins(200, 12, COIN_A) + coins(460, 3, COIN_B) + [(560, 'accel', 0xff)] + coins(800, 2, COIN_A))
