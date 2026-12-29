#!/usr/bin/env python3
"""Writes the inputs for the runs into scripts/: "frame port value".
play: one player. two: cocktail table, player 2 as well. dips: other switches."""
import os, random
D = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'scripts'); os.makedirs(D, exist_ok=True)
def run(name, seed, players, sw, coins=1, last=9000):
    r = random.Random(seed); L = [(0, k, v) for k, v in sw]
    for i in range(coins): L += [(400 + 40 * i, 'sys', 1), (408 + 40 * i, 'sys', 0)]
    # start again and again, with a new coin, so that a game that ended does not end the test
    for f in range(560, last, 1500):
        if f > 560: L += [(f - 120, 'sys', 1), (f - 112, 'sys', 0), (f - 80, 'sys', 1), (f - 72, 'sys', 0)]
        L += [(f, 'sys', 16 * players), (f + 8, 'sys', 0)]
    f = 700
    while f < last:
        d = r.choice([1, 1, 1, 2, 4, 4, 8, 5, 6, 9, 0]); n = r.randint(12, 50)
        for g in range(f, f + n, 8):
            b = r.choice([0, 16, 16, 32])
            L += [(g, 'p1', d | b), (g + 4, 'p1', d)]
            if players == 2: L += [(g, 'p2', d | b), (g + 4, 'p2', d)]
        f += n
    L.sort(key=lambda x: x[0])
    open(f'{D}/{name}.txt', 'w').write(''.join(f'{a} {b} 0x{c:02x}\n' for a, b, c in L))
SETS4 = ['m660', 'm660b', 'm660j', 'alphaxz', 'the26thz']
GONG = ['vsgongf', 'ringfgt', 'ringfgta']
run('play', 1, 1, []); run('play2', 2, 1, [])
run('long', 4, 1, [], 1, 17700)
run('two', 3, 2, [('dsw1', 0x80)], 2)
for s in SETS4: run('two_' + s, 3, 2, [('dsw2', 0x9c | 0x40)], 2)
# Eight runs that give every switch every value: 6 coins in each slot, a service credit, a short
# game, and the freeze switch for a while. dips0 to dips7.
def dips(name, i, sw):
    r = random.Random(100 + i); L = [(0, k, v) for k, v in sw]; d1 = dict(sw)['dsw1']; f = 400
    for b in [1] * 6 + [2] * 6 + [4]: L += [(f, 'sys', b), (f + 8, 'sys', 0)]; f += 16
    L += [(640, 'sys', 16), (648, 'sys', 0), (860, 'dsw1', d1 ^ 0x40), (880, 'dsw1', d1)]
    for f in range(700, 1000, 16): L += [(f, 'p1', r.choice([1, 1, 2, 4, 8, 5]) | r.choice([0, 16, 32]))]
    L.sort(key=lambda x: x[0]); open(f'{D}/{name}.txt', 'w').write(''.join(f'{a} {b} 0x{c:02x}\n' for a, b, c in L))
for i in range(8):
    j = (i + i // 4) % 4                                      # other combinations in the second half
    d1 = i | (7 - i) << 3 | (i & 1) << 7
    dips(f'dips{i}', i, [('dsw1', d1), ('dsw2', i % 4 | j << 2 | (3 - j) << 4 | (i >> 1 & 1) << 6 | (i >> 2 & 1) << 7)])
# Bonus life: the play run with the lowest bonus, and at frame 1090 a score just below it
def bonus(name, dsw2, mem):
    L = [f'0 dsw2 0x{dsw2:02x}'] + open(f'{D}/play.txt').read().split('\n')[:-1] + [f'1090 mem{a:03x} 0x{v:02x}' for a, v in mem]
    L.sort(key=lambda x: int(x.split()[0])); open(f'{D}/{name}.txt', 'w').write('\n'.join(L) + '\n')
bonus('bonus', 0xf4, [(0x20, 0x95), (0x21, 0x29)])                              # 29,950 of 30,000
for s in ('ladymstr', 'ladymstra', 'nunchaku'): bonus('bonus_' + s, 0xf4, [(0x20, 0x80), (0x21, 0x49)])  # 49,800 of 50,000
for s in SETS4: bonus('bonus_' + s, 0x90, [(0x20C, 0), (0x20D, 0x99), (0x20E, 0x95)])   # 99,950 of 100,000
