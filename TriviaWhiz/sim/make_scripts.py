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

# the same with pads, through controls.sv: joy1 joy2, bits 4-8 answers A-E, 9 coin 1, 10 coin 2
def pads(ev):
    o = []; j = [0, 0]
    for f, n, v in sorted(ev):
        if n == 'in0': j[0] = j[0] & ~0x1f0 | (v ^ 0x7f) << 4; o.append((f, 'joy1', j[0]))
        if n == 'in2': j[1] = j[1] & ~0x1f0 | (v ^ 0xff) << 4; o.append((f, 'joy2', j[1]))
        if n == 'in1': j[0] = j[0] & 0x1f0 | (v ^ 0xff) << 9; o.append((f, 'joy1', j[0]))
    return o
write('pad_play', pads(play(6, 2, 9000)))
write('pad_table', pads(play(5, 2, 9000, True)))
write('pad_coins', [e for i, (n, b) in enumerate([(6, 1), (30, 1), (121, 1), (6, 2), (30, 2), (121, 2)]) for e in ((400 + 200 * i, 'joy1', b << 9), (400 + 200 * i + n, 'joy1', 0))])
write('pad_many', [e for i in range(13) for e in ((400 + 40 * i, 'joy1', 0x200), (412 + 40 * i, 'joy1', 0))])
write('pause', [(150, 'pause', 1), (300, 'pause', 0)])
# player 2 of a table puts the first coin in, then a game for two
write('pad_two', [(400, 'joy1', 0x400), (410, 'joy1', 0), (520, 'joy1', 0x200), (530, 'joy1', 0), (640, 'joy2', 0x20), (650, 'joy2', 0)] + [e for i in range(60) for e in ((760 + 55 * i, 'joy1', 0x10 << (i * 2 % 5)), (770 + 55 * i, 'joy1', 0), (785 + 55 * i, 'joy2', 0x10 << (i * 2 % 5)), (795 + 55 * i, 'joy2', 0))])
write('reset', [(400, 'joy1', 0x200), (410, 'joy1', 0), (600, 'reset', 1), (603, 'reset', 0)])
write('pad_long', pads(play(7, 2, 18000)))
# the run on the cab, 2 minutes: seconds and pad buttons (9 coin 1, 10 coin 2, 4 A, 6 C); every press is 0.3 s
CAB = [(20, 9), (24, 4), (28, 4)] + [(34 + 3.5 * i, (4, 6)[i % 2]) for i in range(17)] + [(96, 10), (100, 4), (104, 4)] + [(110 + 3.5 * i, (4, 6)[i % 2]) for i in range(3)]
write('cab', [e for t, b in CAB for e in ((round(t * 59.04), 'joy1', 1 << b), (round((t + .3) * 59.04), 'joy1', 0))])
write('long', play(7, 2, 18000))
write('many', [e for i in range(13) for e in ((400 + 40 * i, 'in1', 0xFE), (412 + 40 * i, 'in1', 0xFF))])
# as pad_two, for the ports; and one player who bets everything and always gives the same answer
write('two', [(400, 'in1', 0xFD), (410, 'in1', 0xFF), (520, 'in1', 0xFE), (530, 'in1', 0xFF), (640, 'in0', 0x7D), (650, 'in0', 0x7F), (640, 'in2', 0xFD), (650, 'in2', 0xFF)] + [e for i in range(60) for e in ((760 + 55 * i, 'in0', 0x7F ^ 1 << (i * 2 % 5)), (770 + 55 * i, 'in0', 0x7F), (785 + 55 * i, 'in2', 0xFF ^ 1 << (i * 2 % 5)), (795 + 55 * i, 'in2', 0xFF))])
for k in range(4): write('zero' + 'abcd'[k], [(300, 'in1', 0xFE), (306, 'in1', 0xFF), (420, 'in0', 0x7E), (426, 'in0', 0x7F), (560, 'in0', 0x7E), (566, 'in0', 0x7F)] + [e for i in range(35) for e in ((700 + 90 * i, 'in0', 0x6F), (706 + 90 * i, 'in0', 0x7F), (745 + 90 * i, 'in0', 0x7F ^ 1 << k), (751 + 90 * i, 'in0', 0x7F))])
# a game for exactly n players: n coins, the number, then answers at random
def players(seed, n, frames):
    ev = []
    for i in range(n): ev += [(300 + 40 * i, 'in1', 0xFE), (306 + 40 * i, 'in1', 0xFF)]
    f = 340 + 40 * n; ev += [(f, 'in0', 0x7F ^ 1 << n - 1), (f + 6, 'in0', 0x7F)]
    return ev + [e for e in play(seed, 0, frames) if e[0] > f + 60 and e[1] == 'in0']
write('three', players(8, 3, 9000))
write('four', players(9, 4, 9000))
