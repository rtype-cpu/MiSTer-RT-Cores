#!/usr/bin/env python3
"""Writes the inputs for the runs into scripts/: "frame port value".
play, play2: one player. two: cocktail table, player 2 as well. long: invulnerable, for a long game.
dips0-dips7: together they use every value of every switch. test, freeze: those two switches.
coins: more coins than the game counts, in both slots."""
import os, random
D = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'scripts'); os.makedirs(D, exist_ok=True)
def write(name, L):
    L.sort(key=lambda x: x[0]); open(f'{D}/{name}.txt', 'w').write(''.join(f'{a} {b} 0x{c:02x}\n' for a, b, c in L))
def run(name, seed, players, sw, first=200, last=9000, sys=0):
    r = random.Random(seed); L = [(0, k, v) for k, v in sw] + ([(0, 'sys', sys)] if sys else [])
    # coins in both slots at first, then a coin and a start now and then, so that the end of a game doesn't end the test
    for i in range(4): L += [(first + 40 * i, 'sys', sys | (1 << (i & 1))), (first + 8 + 40 * i, 'sys', sys)]
    for i, f in enumerate(range(first + 200, last, 300)):
        L += [(f, 'sys', sys | 16 * players), (f + 8, 'sys', sys)]
        if i % 4 == 3: L += [(f + 40, 'sys', sys | 1), (f + 48, 'sys', sys)]
    f = first + 260
    while f < last:                                     # mostly forward, with punches and jumps
        d = r.choice([4, 4, 4, 4, 5, 6, 5, 6, 1, 2, 8, 0]); n = r.randint(12, 50)
        for g in range(f, f + n, 8):
            b = r.choice([0, 0, 16, 32, 32])
            for p in ('p1', 'p2')[:players]: L += [(g, p, d | b), (g + 4, p, d)]
        f += n
    write(name, L)
run('play', 1, 1, []); run('play2', 2, 1, [])
run('two', 3, 2, [('dsw2', 0x41)])
run('long', 5, 1, [('dsw1', 0x80), ('dsw2', 0x03)])
for i in range(8):                                      # 1-3 coins per credit or credits per coin, lives, bonus, difficulty, cabinet and the unnamed ones
    run(f'dips{i}', 10 + i, 1, [('dsw1', i | ((i * 3 + 1) & 7) << 3 | (i & 1) << 7),
        ('dsw2', (i & 3) | (i + 1 & 3) << 2 | (i + 2 & 3) << 4 | (i >> 1 & 1) << 6 | (i >> 2) << 7)], sys=(i & 1) << 3 | (i >> 1 & 1) << 7)
run('test', 20, 1, [], sys=0x40); run('freeze', 21, 1, [('dsw1', 0x40)])
write('coins', [(0, 'dsw1', 0x1b)] + [x for i in range(60) for x in ((200 + 12 * i, 'sys', 1 + i % 2), (206 + 12 * i, 'sys', 0))] + [(1000, 'sys', 16), (1008, 'sys', 0)])
