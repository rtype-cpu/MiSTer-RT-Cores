#!/usr/bin/env python3
"""make_scripts.py [list file]: writes the input scripts for the switch, coin, stick and two-player
runs from the moves in scripts/play.txt, and a list of "name frames" for them.
joyfulr ignores the start button until about frame 850, so every game starts at 1000."""
import glob, os, random, sys
o = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'scripts/')
moves = [(int(f), p, v) for f, p, v in (l.split() for l in open(o + 'play.txt')) if p == 'p1']     # from 1200 on
START = 1000; COIN, SERV, S1, S2 = 1, 4, 8, 16; runs = [('play', 4800)]
def w(n, frames, l):
    open(o + n + '.txt', 'w').write(''.join('%d %s\n' % x for x in sorted(l, key=lambda x: x[0]))); runs.append((n, frames))
def press(f, bit, n=6): return [(f, 'sys 0x%02x' % (0xff & ~bit)), (f + n, 'sys 0xff')]
def base(d1, d2): return [(0, 'dsw1 0x%02x' % d1), (0, 'dsw2 0x%02x' % d2)]
def play(shift=0): return [(f + shift, '%s %s' % (p, v)) for f, p, v in moves]
for f in glob.glob(o + 'dip_*.txt') + glob.glob(o + 'stick*.txt') + glob.glob(o + 'bonus_*.txt') + glob.glob(o + 'continue_*.txt'): os.remove(f)

# two players, two lives each, both cabinets; each player's port moves on its own
for n, c in (('two_cocktail', 0x40), ('two_upright', 0)):
    random.seed(7); l = base(0, 0x04 | c) + press(600, COIN) + press(630, COIN) + press(START, S2) + play(); f = 1200
    while f < 9000: l.append((f, 'p2 0x%02x' % (0xff & ~random.choice((0, 1, 5, 9, 17, 33, 4, 8, 16, 32, 2))))); f += random.randint(12, 50)
    w(n, 5400, l)

# one long game with five lives and other moves: mostly forward, steering and the hand at random
random.seed(11); l = base(0, 0x0c) + press(600, COIN) + press(START, S1); f = 1210
while f < 5400:
    v = 0xff; r = random.random(); v &= ~1 if r < .6 else ~2 if r < .7 else 0xff
    r = random.random(); v &= ~4 if r < .15 else ~8 if r < .3 else 0xff
    r = random.random(); v &= ~16 if r < .3 else ~32 if r < .6 else 0xff
    l.append((f, 'p1 0x%02x' % (v & 0xff))); f += random.randint(8, 40)
w('long', 5400, l)

# coins at the most credits: 1 coin 8 credits, 9 and 99 credits, coins in play as well
l = base(0x0e, 0x08)
for i in range(20): l += press(600 + 20 * i, COIN)
l += press(1100, SERV) + press(1130, SERV) + [(1160, 'sys 0xfe'), (1300, 'sys 0xff')] + press(1400, S1)
for i in range(6): l += press(1700 + 30 * i, COIN)
w('coin_99', 3600, l + play(400))
l = base(0, 0x08)
for i in range(14): l += press(600 + 20 * i, COIN)
w('coin_9', 3600, l + press(START, S1) + play())
# coin and service held for 0.1, 0.5 and 2 seconds and for 1, 2 and 3 frames
l = base(0, 0x08)
for i, b in enumerate((COIN, SERV)):
    for f, n in ((600, 6), (640, 30), (720, 121), (900, 1), (930, 2), (960, 3)): l += press(f + 420 * i, b, n)
w('coin_hold', 1500, l)

# every value of every switch: one run for each coinage value, the others change along
seen = {}; done = set()
for c in range(16):
    v = {'continue': c >> 2 & 1, 'coinage': c, 'bonus1': c & 7, 'bonus2': (c >> 1 & 3) ^ (c & 1), 'lives': (c + 2) & 3, 'again': c >> 3 & 1, 'cabinet': (c >> 1) & 1}
    for k, x in v.items(): seen.setdefault(k, set()).add(x)
    l = base(v['continue'] | c << 1 | v['bonus1'] << 5, v['bonus2'] | v['lives'] << 2 | v['cabinet'] << 6 | v['again'] << 7)
    for i in range(6): l += press(600 + 20 * i, COIN)
    l += press(START, S1) + play()
    for i, s in enumerate((0x09, 0x10, 0x20, 0x30, 0x40, 0x50, 0x60, 0x70, 0x80, 0x90, 0x99)): l.append((1290 + 30 * i, 'ram 0x8157 0x%02x' % s))
    long = c in (2, 6)               # one life: the game ends, then a second game without and with "continue"
    if long: l += press(3240, COIN) + press(3340, S1)
    w('dip_%x' % c, 3840 if long else 1900, l)
want = {'continue': 2, 'coinage': 16, 'bonus1': 8, 'bonus2': 4, 'lives': 4, 'again': 2, 'cabinet': 2}
assert all(len(seen[k]) == n for k, n in want.items()), seen
# the bonus switches: the score goes up by 10000 every 6 frames while the car drives; sound 1A is a bonus
# (score digits: 8157 8156 8155 and a fixed 0)
drive = [(int(f), '%s %s' % (p, v)) for f, p, v in (x.split() for x in open(o + 'long.txt')) if p == 'p1']
for n, (b1, b2, again) in enumerate(((0, 0, 1), (0, 1, 1), (0, 2, 1), (0, 3, 1), (1, 0, 0), (1, 1, 0), (2, 0, 1), (3, 0, 0), (4, 1, 0), (5, 0, 0), (6, 2, 0), (7, 0, 1))):
    l = base(b1 << 5, b2 | 0x0c | again << 7) + press(600, COIN) + press(START, S1) + drive
    for i in range(1, 20): l += [(1286 + 6 * i, 'ram 0x8157 0x%02x' % (i // 10)), (1286 + 6 * i, 'ram 0x8156 0x%02x' % (i % 10 << 4))]
    w('bonus_%x' % n, 1440, l)
# "continue": the next game must start within 600 frames of the end of the first, then player 1's progress
# (8134, 8135) is kept
for c in (0, 1): w('continue_%d' % c, 2400, base(c, 0x00) + press(600, COIN) + press(640, COIN) + press(START, S1) + press(2000, S1) + play())
l = [(0, 'dsw1 0x00'), (0, 'dsw2 0x18'), (400, 'dsw2 0x08'), (1900, 'dsw2 0x18'), (2100, 'dsw2 0x08')] + press(1200, COIN) + press(1400, S1)
w('dip_freeze', 3000, l + play(400))
w('dip_attract', 3600, base(0, 0x08)); w('dip_demosound', 2400, base(0, 0x28))

# the sticks one direction at a time, in one game
l = base(0, 0x0c) + press(600, COIN) + press(START, S1)
for i, b in enumerate((1, 2, 4, 8, 16, 32, 1 | 8, 2 | 4)): l += [(1290 + 60 * i, 'p1 0x%02x' % (0xff & ~b)), (1330 + 60 * i, 'p1 0xff')]
w('sticks', 1900, l)
if len(sys.argv) > 1: open(sys.argv[1], 'w').write(''.join('%s %d\n' % r for r in runs))
print(len(runs), 'runs,', sum(n for _, n in runs), 'frames for each set')
