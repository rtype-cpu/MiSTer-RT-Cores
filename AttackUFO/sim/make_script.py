"""Writes an input script: make_script.py kind start pictures seed
kind: one, two (players), coins (many coins), long (one player, more coins and starts)
Lines: picture field value"""
import sys, random
kind, start, end, seed = sys.argv[1], int(sys.argv[2]), int(sys.argv[3]), int(sys.argv[4]); R = random.Random(seed); out = []
def press(f, n, d=6): out.extend([(f, n, 1), (f + d, n, 0)])
if kind == 'coins':
    f = start
    while f < end - 700: press(f, 'Coin_1', 5); f += 10
    press(end - 600, '1_Player_Start', 30)
elif kind == 'start':    # coins and start only, for mame_play.lua
    for i in range(seed): press(start + 40 * i, 'Coin_1')
    press(start + 450, '2_Players_Start' if seed == 2 else '1_Player_Start', 120)
else:
    n = 2 if kind == 'two' else 1
    for i in range(n): press(start + 40 * i, 'Coin_1')
    f = start + 450; press(f, '2_Players_Start' if n == 2 else '1_Player_Start', 120)
    for p in range(1, n + 1):
        f = start + 580 + 7 * p
        while f < end: press(f, f'P{p}_Button_1', 4); f += R.randint(8, 24)
        f = start + 580
        while f < end:
            d = R.randint(5, 50); press(f, f'P{p}_' + R.choice(['Left', 'Right']), d); f += d + R.randint(1, 15)
print('\n'.join('%d %s %d' % x for x in sorted(out) if x[0] < end))
