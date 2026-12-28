#!/usr/bin/env python3
"""make_scripts.py <folder>: input scripts "frame name value" for MAME and the simulation. in0 in1 in2 are the ports, active low."""
import random, sys
out = sys.argv[1]
def write(name, ev):
    open(f'{out}/{name}.txt', 'w').write(''.join(f'{f} {n} {v}\n' for f, n, v in sorted(ev)))
def play(seed, coins, frames, cocktail=False, only=None):
    r = random.Random(seed); ev = []; f = 300
    for i in range(coins):
        k = 0xFF ^ (1 << (r.random() < .4)); ev += [(f, 'in1', k), (f + 6, 'in1', 0xFF)]; f += r.randrange(20, 60)
    f += 60
    while f < frames:
        b = r.choice(only or [1, 1, 2, 2, 4, 4, 8, 8, 16, 16]); n = r.randrange(4, 12)
        p = 'in2' if cocktail and r.random() < .5 else 'in0'; idle = 0xFF if p == 'in2' else 0x7F
        ev += [(f, p, idle ^ b), (f + n, p, idle)]; f += n + r.randrange(8, 70)
        if r.random() < .02: ev += [(f, 'in1', 0xFE), (f + 6, 'in1', 0xFF)]; f += 30
    return ev
write('demo', [])
write('play1', play(1, 1, 9000))
write('play2', play(2, 2, 9000))
write('play3', play(3, 3, 9000))
write('play4', play(4, 4, 9000))
write('table', play(5, 2, 9000, True))
write('books', [(400, 'in1', 0xFB), (420, 'in1', 0xFF), (700, 'in0', 0x7E), (706, 'in0', 0x7F), (1000, 'in1', 0xFB), (1150, 'in1', 0xFF)])
write('test', [(400, 'in1', 0xF7), (420, 'in1', 0xFF)] + [e for i in range(20) for e in ((600 + 100 * i, 'in0', 0x7F ^ (1 << i % 5)), (610 + 100 * i, 'in0', 0x7F))])
write('coins', [e for i, (n, b) in enumerate([(6, 1), (30, 1), (120, 1), (6, 2), (30, 2), (120, 2)]) for e in ((400 + 200 * i, 'in1', 0xFF ^ b), (400 + 200 * i + n, 'in1', 0xFF))])
