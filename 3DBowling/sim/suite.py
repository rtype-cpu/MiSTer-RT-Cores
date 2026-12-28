#!/usr/bin/env python3
"""suite.py <folder> : writes the input scripts of the comparison and prints the list: name pictures script switches"""
import random, sys, os
d = sys.argv[1]; os.makedirs(d, exist_ok=True)
def save(n, l): open(f'{d}/{n}.txt', 'w').write(''.join(f'{t} {p} {v:#x}\n' for t, p, v in sorted(l, key=lambda x: x[0])))
def press(l, t, p, v, n): l += [(t, p, v), (t + n, p, 0)]
def game(two, last, seed, coin=6):
    r = random.Random(seed); l = []; press(l, 120, 'coin', 1, coin); press(l, 400, 'p2' if two else 'p1', 0x40, 20); t = 600
    while t < last:
        for p in ('p1', 'p2') if two else ('p1',):
            press(l, t + r.randrange(5), p, r.choice((0x10, 0x20)), r.randrange(6, 30))
            press(l, t + 45, p, r.choice((0x04, 0x08)), 12)
            if r.random() < .7: press(l, t + 70 + r.randrange(40), p, r.choice((0x01, 0x02)), r.randrange(4, 40))
        t += 160
    return l
save('play', game(0, 5400, 1)); save('two', game(1, 5400, 2)); save('second', game(0, 5400, 3))
l = []; press(l, 120, 'coin', 1, 6); press(l, 170, 'coin', 1, 6); press(l, 400, 'p1', 0x40, 20); save('sw', l)
l = []; press(l, 120, 'coin', 1, 6); press(l, 400, 'p1', 0x40, 20); save('wait', l)
for n, k in (('coin6', 6), ('coin30', 30), ('coin120', 120)): l = []; press(l, 120, 'coin', 1, k); press(l, 500, 'p1', 0x40, 20); save(n, l)
for s, n in ((1, 'pins1'), (2, 'pins0')):          # aimed at the pins; MAME 0.276 moves at half speed
    r = random.Random(4); l = []; press(l, 120, 'coin', 1, 6); press(l, 400, 'p2', 0x40, 20); t = 590; p = 'p1'
    while t < 5000 * s:
        for p, side in (('p1', 0x20), ('p2', 0x10)):
            press(l, t, p, side, r.randrange(38, 95) * s); press(l, t + 110 * s, p, r.choice((0x04, 0x08)), 12)
            if r.random() < .5: press(l, t + 125 * s, p, r.choice((0x01, 0x02)), r.randrange(10, 60))
        t += 340 * s
    save(n, l)
print('demo 3700 - 0'); print('play 5000 play.txt 0'); print('two 5000 two.txt 0'); print('beer 5000 second.txt 0x18')
print('pins0 6000 pins0.txt 0   # MAME 0.276 only'); print('pins1 6000 pins1.txt 0   # board timing only')
for s in (0x01, 0x02, 0x03): print(f'sw{s:02x} 1100 wait.txt {s:#x}')
for s in (0x04, 0x08, 0x10, 0x20, 0x30, 0x40, 0x80, 0xff): print(f'sw{s:02x} 700 sw.txt {s:#x}')
for n in ('coin6', 'coin30', 'coin120'): print(f'{n} 620 {n}.txt 0x04')
