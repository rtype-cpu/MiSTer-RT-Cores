#!/usr/bin/env python3
"""Inputs and EEPROM images for the settings, coin and long runs. make_tests.py <eeprom.ic7> <output folder>
Writes in_<run>.txt, ee_<run>.bin and runs.txt (run, pictures)."""
import os, random, sys
base, out = open(sys.argv[1], 'rb').read(), sys.argv[2]
os.makedirs(out, exist_ok=True)
runs = []


def save(name, frames, ev, **b):
    e = bytearray(base)
    for k, v in b.items(): e[int(k[1:])] = v
    open(f'{out}/ee_{name}.bin', 'wb').write(e)
    with open(f'{out}/in_{name}.txt', 'w') as f:
        for t, n, v in sorted(ev): print(t, n, v, sep='\t', file=f)
    runs.append((name, frames))


def tap(ev, f, n, l=5): ev += [(f, n, 1), (f + l, n, 0)]


def play(ev, seed, first, last, pl='P1'):
    r = random.Random(seed); f, cur = first, None
    while f < last:
        d = r.choice(['Up', 'Down', 'Left', 'Right'])
        if cur: ev.append((f, f'{pl} {cur}', 0))
        ev.append((f, f'{pl} {d}', 1)); cur = d
        if r.random() < .5: tap(ev, f + 7, f'{pl} Button {r.choice([1, 2])}')
        f += r.randint(14, 60)
    ev.append((f, f'{pl} {cur}', 0))


# Coins: presses of 1 to 100 pictures on both slots, over 100 coins, a start, coins during play
ev = []; f = 300
for l in (1, 2, 3, 5, 10, 25, 50, 100): tap(ev, f, 'Coin 1', l); f += l + 30
for l in (1, 2, 3, 5, 10, 25, 50, 100): tap(ev, f, 'Coin 2', l); f += l + 30
for i in range(110): tap(ev, f, ('Coin 2', 'Coin 1')[i & 1]); f += 12
tap(ev, f + 30, '1 Player Start'); f += 200
for i in range(4): tap(ev, f, ('Coin 2', 'Coin 1')[i & 1]); f += 20
save('coins', f + 100, ev)

# Free Play, with coins pressed all the same
ev = []
for i in range(6): tap(ev, 300 + 30 * i, ('Coin 2', 'Coin 1')[i & 1])
tap(ev, 700, '2 Players Start'); play(ev, 5, 800, 3000); play(ev, 6, 800, 3000, 'P2')
save('free', 3000, ev, b56=0, b57=0)

# Tilt, in the demo and in play
ev = []; tap(ev, 400, 'Tilt', 30)
for t in (700, 1500): tap(ev, t, 'Coin 1'); tap(ev, t + 60, '1 Player Start')
tap(ev, 1100, 'Tilt', 30); play(ev, 7, 820, 2000)
save('tilt', 2000, ev)

# Every value of every setting: coins and credits 1 to 9 on both slots, extra reserve digits 0 to 9,
# reserves 1 to 9, difficulty 0 to 3, cocktail off and on
for k in range(1, 11):
    ev = []; f = 300
    for i in range(10): tap(ev, f, 'Coin 1'); tap(ev, f + 14, 'Coin 2'); f += 28
    tap(ev, 700, '1 Player Start' if k & 1 else '2 Players Start')
    n = 5000 if k in (1, 2) else 2500
    play(ev, k, 800, n); play(ev, k + 20, 800, n, 'P2')
    m = k if k < 10 else 5
    save(f'set{k}', n, ev, b56=m << 4 | 10 - m, b57=(10 - m) << 4 | m, b58=(k % 10) << 4 | (k * 3 + 1) % 10,
         b59=(~k & 1) << 7 | k % 4 << 4 | m)

# The settings menu with random joystick and Ink presses, then left with 1P
for s in (1, 2, 3):
    r = random.Random(s); ev = [(300, 'Service', 1), (330, 'Service', 0)]
    tap(ev, 1000, '1 Player Start', 12); tap(ev, 1000, '2 Players Start', 12); f = 1200
    while f < 2900: tap(ev, f, r.choice(['P1 Button 1'] * 3 + ['P1 Up', 'P1 Down', 'P1 Left', 'P1 Right', 'P1 Down'])); f += r.randint(12, 40)
    tap(ev, 3000, '1 Player Start')
    save(f"menu{s}", 3600, ev, b59=(~s & 1) << 7 | 0x23)

# Five minutes: a coin and a start again and again, one and two players in turn
ev = []
for i, t in enumerate(range(500, 14500, 1000)): tap(ev, t, ('Coin 2', 'Coin 1')[i & 1]); tap(ev, t + 20, 'Coin 1'); tap(ev, t + 60, ('1 Player Start', '2 Players Start')[i & 1])
play(ev, 50, 800, 15000); play(ev, 51, 800, 15000, 'P2')
save('long', 15000, ev, b59=0x21)
print(*(f'{a} {b}' for a, b in runs), sep='\n', file=open(f'{out}/runs.txt', 'w'))
