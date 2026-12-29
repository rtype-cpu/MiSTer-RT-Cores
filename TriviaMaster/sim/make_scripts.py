#!/usr/bin/env python3
"""make_scripts.py <folder>: input scripts "frame name value" for MAME and the simulation. in0 in1 are the ports, active low."""
import random, sys
out = sys.argv[1]
def write(name, ev):
    open(f'{out}/{name}.txt', 'w').write(''.join(f'{f} {n} {v}\n' for f, n, v in sorted(ev, key=lambda e: e[0])))
def play(seed, coins, frames, both=False, slow=70):
    r = random.Random(seed); ev = []; f = 200
    for i in range(coins): ev += [(f, 'coin', 1), (f + 6, 'coin', 0)]; f += r.randrange(12, 60)
    for p in range(coins):                                       # start with as many players as coins
        ev += [(f, 'in0', 0xFF ^ (0x80 >> (coins - 1))), (f + 8, 'in0', 0xFF)]; f += 40
    while f < frames:
        b = r.choice([0x80, 0x40, 0x20, 0x10]); n = r.randrange(4, 14)
        for p in (['in0', 'in1'] if both else ['in0']): ev += [(f, p, 0xFF ^ b), (f + n, p, 0xFF)]
        f += n + r.randrange(8, slow)
        if r.random() < .02: ev += [(f, 'coin', 1), (f + 6, 'coin', 0)]; f += 30
    return ev
write('demo', [])
for i in range(1, 5): write(f'play{i}', play(i, i, 20000))
write('table', play(5, 2, 20000, True))
write('fast', play(6, 2, 20000, True, 20))
write('coins', [e for i, n in enumerate([6, 30, 120, 1, 2, 3]) for e in ((200 + 200 * i, 'coin', 1), (200 + 200 * i + n, 'coin', 0))])
write('test', [(1, 'in0', 0xF0)] + [e for i, b in enumerate([0x40, 0x20, 0x80, 0x40, 0x40, 0x20, 0x20, 0x80, 0x10, 0x10, 0x40, 0x80, 0x10] * 3) for e in ((150 + 90 * i, 'in0', 0xF0 ^ b), (160 + 90 * i, 'in0', 0xF0))])
