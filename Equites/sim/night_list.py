#!/usr/bin/env python3
"""List of long runs, one a line: set mod kind pictures in1 inputs.   usage: night_list.py > list.txt
Kinds: demo, play, two, cocktail, one for each switch value, and own (the core as built, not compared).
The play is random but always the same: a stick direction or two, fire buttons, and a coin and start now and then."""
import random
def play(seed, n, two):
    r = random.Random(seed); e = []
    def put(f, p, k, l): e.append(f'{f}:{p}:{k:x}:{l}')
    for f in (560, 590, 620): put(f, 'IN1', 0x100, 6)
    if two:
        for f in (650, 680, 710): put(f, 'IN1', 0x200, 6)
    st = 0x8000 if two else 0x80; put(800, 'IN0', st, 6); f = 860; k = 0
    while f < n - 60:
        l = r.randint(12, 50); d = r.choice([1, 2, 4, 8, 5, 9, 6, 10])
        b = r.choice([0x10, 0x10, 0x20, 0x40]); put(f, 'IN0', d * 0x101 if two else d, l)
        for g in range(f, f + l - 8, 12): put(g, 'IN0', b * 0x101 if two else b, 5)
        f += l + 2; k += 1
        if k % 30 == 0:
            put(f, 'IN1', 0x100, 6); put(f + 20, 'IN1', 0x100, 6); put(f + 60, 'IN0', st, 6); f += 80
    return ';'.join(e)
G = {'equites': (0, 0x0C, [0x08, 0x04, 0x1C, 0x2C, 0x4C, 0x8C, 0xCC]), 'gekisou': (2, 0, []),
     'bullfgtr': (1, 0x40, [0x44, 0x48, 0x4C, 0x60, 0x00, 0xD0, 0xC0, 0x50]),
     'kouyakyu': (1, 0x40, [0x44, 0x48, 0x4C, 0x60, 0x00, 0xD0, 0xC0, 0x50]), 'equitess': (0, 0x0C, []), 'bullfgtrs': (1, 0x40, [])}
L = lambda s, m, k, n, i, p: print(s, m, k, n, f'{i:02X}', p or '-')
if __name__ == '__main__':
    for s, (m, i, v) in G.items(): L(s, m, 'play', 5400, i, play(s[:6], 5400, 0))
    for s in ('equites', 'gekisou', 'bullfgtr', 'kouyakyu'): L(s, G[s][0], 'two', 5400, G[s][1], play(s + '2', 5400, 1))
    L('equites', 0, 'cocktail', 5400, 0x08, play('cocktail', 5400, 1))
    for s, (m, i, v) in G.items():
        for x in v: L(s, m, f'dip{x:02X}', 1700, x, play(s, 1700, 0))
    for s, (m, i, v) in G.items(): L(s, m, 'demo', 3600, i, '')
    for s in ('equites', 'gekisou', 'bullfgtr', 'kouyakyu'): L(s, G[s][0], 'own', 17760, G[s][1], play(s + 'own', 17760, 0))
