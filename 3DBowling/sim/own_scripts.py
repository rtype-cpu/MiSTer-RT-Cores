#!/usr/bin/env python3
"""own_scripts.py <folder> : scripts for tb_own.cpp"""
import random, sys
d = sys.argv[1]
def save(n, l): open(f'{d}/own_{n}.txt', 'w').write(''.join(f'{int(t)} {s} {v}\n' for t, s, v in sorted(l, key=lambda x: x[0])))
def press(l, t, s, n): l += [(t, s, 1), (t + n, s, 0)]
def game(two, last, seed, b='b', begin=0):
    r = random.Random(seed); l = []; press(l, begin + 2500, 'a.coin', 100); press(l, begin + 6000, (b + ('.start' if b == 'b' else '.start2')) if two else 'a.start', 200); t = begin + 9000
    while t < last:
        for p in ('a', b) if two else ('a',):
            press(l, t, p + r.choice(('.left', '.right')), r.randrange(50, 500)); press(l, t + 700, p + r.choice(('.fast', '.slow')), 150)
            if r.random() < .7: press(l, t + 950 + r.randrange(300), p + r.choice(('.hookl', '.hookr')), r.randrange(80, 600))
        t += 1900
    return l
save('long', game(1, 300000, 5)); save('thirty', game(0, 30000, 6)); save('onepad', [(0, 'onepad', 1), (0, 'cocktail', 1)] + game(1, 60000, 7, 'a')); save('flip', [(0, 'flip', 1)] + game(0, 30000, 6))
save('sound', [(0, 'sound', 1)] + game(0, 60000, 8))
l = []; t = 300
for v in range(16): l += [(t, 'h', v)]; t += 120
l += [(t, 'h', 0)]; t += 100
for v in range(16): l += [(t, 'v', v)]; t += 120
l += [(t, 'v', 0), (t + 200, 'reset', 1), (t + 330, 'reset', 0), (t + 500, 'loadrom', 1)]; save('place', l)
l = []
for i, k in enumerate((100, 500, 2000)): press(l, 2500 + 3000 * i, 'a.coin', k)
press(l, 12000, 'b.coin', 100); save('coins', l)
l = [(0, 'dummy', 0)][:0]; t = 2500
for pad in ('a.coin', 'b.coin'):
    for k in (20, 100, 500, 2000): press(l, t, pad, k); t += 3000
save('coin8', l)
l = game(1, 45000, 9, begin=6000); t = 1000                 # many coins, so that pauses fall into them
while t < 44000: press(l, t, random.Random(t).choice(('a.coin', 'b.coin')), 300 + t % 500); t += 1300
save('coinpause', l); save('hops', game(1, 30000, 10))
def lengths(seed):
    r = random.Random(seed); k = [20, 20, 100, 100, 500, 500, 2000, 2000] + [int(20 * 100 ** r.random()) for _ in range(52)]; r.shuffle(k); return k
for n, pad in (('a', 'a.coin'), ('b', 'b.coin')):          # 60 coins, switches 04: a credit each
    l = []; t = 1000; r = random.Random(3)
    for k in lengths(n): press(l, t, pad, k); t += k + 550 + r.randrange(300)
    save('press_coin_' + n, l); print(f'press_coin_{n} {t + 500}')
for n, key in (('start', 'a.start'), ('start2a', 'a.start2'), ('start2b', 'b.start')):   # 60 games in 4 parts: reset, coin, instructions, start
    for part in range(4):
        l = []; t = 1000
        for k in lengths(n)[part * 15:part * 15 + 15]: l += [(t, 'reset', 1), (t + 50, 'reset', 0)]; press(l, t + 700, 'a.coin', 100); press(l, t + 3700, key, k); t += 3900 + k
        save(f'press_{n}_{part}', l); print(f'press_{n}_{part} {t + 200}')
