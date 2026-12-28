#!/usr/bin/env python3
"""make_scripts.py <folder>
Input scripts for tb and cap.lua (lines "frame name value", ports active low) and the
list of runs: name, set, frames, every, script (runs.txt)."""
import os, random, sys
out = sys.argv[1]; os.makedirs(out, exist_ok=True)
RIGHT, B1, COIN1, COIN2, B2, START2, START1, LEFT = (1 << i for i in range(8))
SERVICE = 0x08
SETS = {'spcforce': 0xAA, 'spcforc2': 0x2A, 'meteor': 0x2A, 'meteors': 0x2A}
runs = []

class Script:
    def __init__(s, dsw): s.l = [(0, 'dsw', dsw)]
    def hold(s, port, bits, a, n): s.l += [(a, port, 0xFF & ~bits), (a + n, port, 0xFF)]
    def start(s, two, at=60, coins=2):
        for i in range(coins): s.hold('p1', COIN1, at + 40 * i, 8)
        s.hold('p1', START2 if two else START1, at + 40 * coins + 60, 10)
        return at + 40 * coins + 100
    def play(s, a, b, seed, both=False):
        """moves and shoots at random; both: player 2 has controls of their own"""
        r = random.Random(seed)
        for port in ('p1', 'p2') if both else ('p1',):
            f = a
            while f < b:
                s.l.append((f, port, 0xFF & ~(r.choice([0, LEFT, RIGHT]) | r.choice([0, B1, B1, B2, B1 | B2])))); f += r.randint(4, 24)
            s.l.append((b, port, 0xFF))
    def save(s, name, game, frames, every):
        with open(f'{out}/{name}.txt', 'w', newline='\n') as f:
            for l in sorted(s.l, key=lambda t: t[0]): f.write('%d %s %d\n' % l)
        runs.append((name, game, frames, every, f'{name}.txt'))

LONG = 3700                                                  # 61 s
for n, (g, d) in enumerate(SETS.items()):
    Script(d).save(f'{g}_demo', g, LONG, 20)
    s = Script(d & ~0x18); a = s.start(True); s.play(a, LONG, 10 + n)    # 2 lives, so both players get their turns
    s.save(f'{g}_two', g, LONG, 20)
    # every value of every switch, with a coin in both slots and a game
    alone = [v for v in (0, 1, 2, 3) if v != d & 3], [4], [v for v in (0, 8, 16, 24) if v != d & 24], [d & 32 ^ 32], [d & 64 ^ 64], [d & 128 ^ 128]
    for mask, values in zip((3, 4, 24, 32, 64, 128), alone):
        for v in values:
            s = Script(d & ~mask | v); s.hold('p1', COIN2, 60, 8); s.hold('p1', COIN1, 110, 8); s.hold('p1', COIN1, 160, 8)
            s.hold('p1', START1, 260, 10); s.play(320, 900, 50)
            s.save(f'{g}_dsw{mask:02X}_{v:02X}', g, 900, 10)
    # every input alone, in the demo and in a game
    s = Script(d); f = 60
    for port, bits in [('p1', x) for x in (RIGHT, LEFT, B1, B2, COIN2, START1)] + [('p2', x) for x in (RIGHT, LEFT, B1, B2, SERVICE)]:
        s.hold(port, bits, f, 12); f += 60
    for port, bits in [('p1', x) for x in (COIN1, START2, RIGHT, LEFT, B1, B2, COIN2)] + [('p2', x) for x in (RIGHT, LEFT, B1, B2, SERVICE)]:
        s.hold(port, bits, f, 20); f += 50
    s.save(f'{g}_inputs', g, 1400, 10)
    # more coins than the counter shows, then a game; and coins with free play
    s = Script(d | 4)
    for i in range(24): s.hold('p1', COIN2, 60 + 24 * i, 8)
    s.hold('p1', START1, 700, 10); s.save(f'{g}_coins', g, 900, 10)
    s = Script(d | 3)
    for i in range(3): s.hold('p1', COIN1 if i else COIN2, 60 + 40 * i, 8)
    s.hold('p1', START2, 240, 10); s.play(300, 900, 60); s.save(f'{g}_free', g, 900, 10)
s = Script(0x2A & ~0x18); a = s.start(True); s.play(a, LONG, 10, True); s.save('spcforce_table', 'spcforce', LONG, 20)
open(out + '/runs.txt', 'w', newline='\n').write(''.join('%s %s %d %d %s\n' % r for r in runs))
print(len(runs), 'runs,', sum(r[2] for r in runs), 'frames')
