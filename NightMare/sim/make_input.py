#!/usr/bin/env python3
"""Input script for cap.lua. make_input.py <kind> <seed> > file"""
import random, sys
kind, seed = sys.argv[1], int(sys.argv[2])
random.seed(seed)
ev = []
def tap(f, name, n=6): ev.append((f, name, 1)); ev.append((f + n, name, 0))
if kind in ('play', 'two'):
    tap(500, 'Coin 1'); tap(560, 'Coin 1'); tap(620, 'Coin 2')
    tap(700, '1 Player Start' if kind == 'play' else '2 Players Start')
    for pl in ('P1', 'P2') if kind == 'two' else ('P1',):
        f, cur = 800, None
        while f < 20000:
            d = random.choice(['Up', 'Down', 'Left', 'Right'])
            if cur: ev.append((f, f'{pl} {cur}', 0))
            ev.append((f, f'{pl} {d}', 1)); cur = d
            if random.random() < .5: tap(f + 7, f'{pl} Button {random.choice([1, 2])}', 5)
            f += random.randint(14, 60)
elif kind == 'service':
    ev.append((300, 'Service', 1)); ev.append((330, 'Service', 0))
    tap(500, '1 Player Start', 12); ev += [(500, '2 Players Start', 1), (512, '2 Players Start', 0)]
for f, n, v in sorted(ev): print(f, n, v, sep='\t')
