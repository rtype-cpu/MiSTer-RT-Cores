#!/usr/bin/env python3
"""Writes sim/scripts/*.txt: coins, start and players who move about and shoot.
play = one player, two = two players at a table cabinet, twoup = two players, upright,
coins = coin presses of 0.1, 0.5 and 2 s, tilt, and more coins than the 9 credits allowed"""
import os, random
D = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'scripts'); os.makedirs(D, exist_ok=True)
R, L, FIRE, S1, S2, COIN, TILT = 1, 2, 16, 32, 64, 128, 256
def put(n, o): open(os.path.join(D, n + '.txt'), 'w').write(''.join(f'{a} {b} 0x{c:02X}\n' for a, b, c in sorted(o, key=lambda t: t[0])))
def player(name, start, last, seed):
    random.seed(seed); f = start; o = []
    while f < last:
        d = random.choice([0, R, L]); n = random.randint(12, 60); e = min(f + n, last); o.append((f, name, d))
        while f + 14 < e: f += random.randint(4, 8); o += [(f, name, d | FIRE), (f + 5, name, d)]; f += 6
        f = max(f, e)
    return o + [(last, name, 0)]
N = 6000
put('play', [(60, 'joy1', COIN), (66, 'joy1', 0), (130, 'joy1', S1), (140, 'joy1', 0)] + player('joy1', 300, N, 1))
two = [(60, 'joy1', COIN), (66, 'joy1', 0), (80, 'joy2', COIN), (86, 'joy2', 0), (130, 'joy1', S2), (140, 'joy1', 0)]
put('two', [(0, 'dsw', 0xE0)] + two + player('joy1', 300, N, 2) + player('joy2', 303, N, 3))
put('twoup', [(0, 'dsw', 0xE4)] + two + player('joy1', 300, N, 4))
o = []; f = 60
for n in (6, 30, 120): o += [(f, 'joy1', COIN), (f + n, 'joy1', 0)]; f += n + 30
for i in range(8): o += [(f, 'joy2', COIN), (f + 6, 'joy2', 0)]; f += 14
o += [(f + 20, 'joy1', S1), (f + 30, 'joy1', 0), (f + 200, 'joy1', TILT), (f + 206, 'joy1', 0)]
put('coins', o)
# every value of the DIP switches: a coin, a start and some play with each
for d in (0xE4, 0xE5, 0xE6, 0xE7, 0xED, 0xF5, 0xC5, 0xA5, 0x65):
    put(f'dip{d:02X}', [(0, 'dsw', d), (60, 'joy1', COIN), (66, 'joy1', 0), (130, 'joy1', S1), (140, 'joy1', 0)] + player('joy1', 300, 600, d))
# the big objects: the enemies left (41C1) are set to 0 again and again, which ends the round, with 5 ships (41C3)
b = [(60, 'joy1', COIN), (66, 'joy1', 0), (130, 'joy1', S1), (140, 'joy1', 0)] + player('joy1', 300, N, 7)
put('boss', b + [(f, 'poke41C1', 0) for f in range(460, N, 700)] + [(f, 'poke41C3', 5) for f in range(400, N, 200)])
# the large saucers and the ship being hit. An active flag is set or a timer (404D) is cleared from outside, everything after that is the program
def poke(name, seed, a, v, every, first=400):
    random.seed(seed); o = [(60, 'joy1', COIN), (66, 'joy1', 0), (130, 'joy1', S1), (140, 'joy1', 0)]; f = 300; d = 0
    while f < 2700:
        if (f // 60) % 2 == 0: d = random.choice([0, R, L, R, L])
        o += [(f, 'joy1', d | FIRE), (f + 4, 'joy1', d)]; f += random.choice([8, 10, 12])
    put(name, o + [(g, f'poke{a:04X}', v) for g in range(first, 2700, every)] + [(g, 'poke41C3', 5) for g in range(400, 2700, 100)])
for s in (23, 26, 27, 31): poke(f'big{s}', s, 0x404D, 0, 60, 380)
for s in (50, 52): poke(f'big{s}', s, 0x403E, 255, 160)
poke('big60', 60, 0x4045, 255, 300)
# coin buttons of both players held 0.02 to 2 s, for timed= of tb: presses at any moment, credits set back to 1 now and then
def coins_timed(name, seed, start):
    random.seed(seed); t = start; o = []; n = 0
    for length, times in ((.02, 8), (.03, 4), (.05, 4), (.1, 2), (.2, 2), (.5, 2), (1, 1), (2, 1)):
        for b in ('coin1', 'coin2') * times:
            if n % 6 == 0: o.append(f'{t:.5f} poke41E2 0x01'); t += .02
            o += [f'{t:.5f} {b} 0x80', f'{t + length:.5f} {b} 0']; t += length + random.uniform(.12, .3); n += 1
    open(os.path.join(D, name + '.txt'), 'w').write('\n'.join(o) + '\n'); return t
coins_timed('hold_attract', 1, 3); coins_timed('hold_play', 2, 6)
# long games with 5 ships (Lives, DIP E7): one of these seeds is compared for more than 60 s
import sys
for s in map(int, sys.argv[1:]): put(f'long{s}', [(0, 'dsw', 0xE7), (60, 'joy1', COIN), (66, 'joy1', 0), (130, 'joy1', S1), (140, 'joy1', 0)] + player('joy1', 300, N, s))
