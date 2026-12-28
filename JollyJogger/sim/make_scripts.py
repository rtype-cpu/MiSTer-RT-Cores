#!/usr/bin/env python3
"""Writes the input scripts of the two-player, switch and test mode runs into scripts/ and
prints the names of the switch runs."""
import os, random
D = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'scripts')
def w(n, L): open(f'{D}/{n}.txt', 'w').write('\n'.join(L) + '\n')
COIN = [f'{300 + 20 * k} sys 0x04' if i == 0 else f'{308 + 20 * k} sys 0' for k in range(2) for i in range(2)] + ['360 sys 0x08', '368 sys 0', '380 sys 0x08', '388 sys 0']
def moves(g, end, seed):
    R = random.Random(seed); L = []; f = 560
    while f < end:
        if g == 'jollyjgr': v = R.choice([1, 2, 4, 8]) * 16 + R.choice([1, 2, 4, 8]); f2 = f + R.randint(8, 45); L += [f'{f} play {v}']
        else:
            m = R.choice([0, 1, 2]); n = R.choice([0, 1, 2]); v = m | R.choice([0, 4, 8]) | n << 4 | R.choice([0, 0x40, 0x80])
            f2 = f + R.randint(8, 30); L += [f'{f} play {v}', f'{f2 - 4} play {m | n << 4}']
        f = f2
    return L
start = lambda b: [f'440 sys {b}', '450 sys 0']
w('two_jollyjgr', ['0 dsw1 0x02'] + COIN + start(0x20) + moves('jollyjgr', 6000, 3))
w('two_fspiderb', ['0 dsw2 0x30'] + COIN + start(0x20) + moves('fspiderb', 6000, 4))
w('flip_jollyjgr', ['0 dsw1 0xC2'] + COIN + start(0x10) + moves('jollyjgr', 6000, 5))
w('nohit_jollyjgr', ['0 dsw2 0x4F'] + COIN + start(0x10) + moves('jollyjgr', 12000, 6))
w('test_jollyjgr', ['0 dsw1 0xA2'] + [f'{200 + 90 * k + j * 10} sys {v}' for k in range(18) for j, v in enumerate((0x80, 0))] + [f'{245 + 90 * k} play {1 << k % 8}' for k in range(18)])
# five minutes of play by one player: a coin and Start again every 8 seconds
def long(g):
    # 2920 is moved: the slots of Frog & Spiders open 2 pictures later, and MAME counts a coin held over that moment
    again = [x for f in (2924 if f == 2920 else f for f in range(1000, 18000, 480)) for x in (f'{f} sys 4', f'{f + 8} sys 0', f'{f + 40} sys 0x10', f'{f + 50} sys 0')]
    w('long_' + g, COIN + start(0x10) + again + moves(g, 18000, 8))
long('jollyjgr'); long('fspiderb')
runs = []
def dip(g, port, base, mask, values):
    for v in values:
        x = base & ~mask | v
        if x == base: continue
        n = f'{port}x{x:02X}'; runs.append(f'{g}/{n}')
        w(f'{n}_{g}', [f'0 {port} {x}'] + COIN + start(0x10) + moves(g, 900, 7))
J = 'jollyjgr'; F = 'fspiderb'
dip(J, 'dsw1', 0x82, 0x03, (3, 1, 0)); dip(J, 'dsw1', 0x82, 0x04, (4,)); dip(J, 'dsw1', 0x82, 0x18, (0x18, 0x10, 8))
dip(J, 'dsw2', 0x0F, 0x03, (0, 1, 2)); dip(J, 'dsw2', 0x0F, 0x0C, (8, 4, 0))
for b in (0x10, 0x20, 0x80): dip(J, 'dsw2', 0x0F, b, (b,))
dip(F, 'dsw1', 0xFF, 0xFF, [n * 16 + (15 - n) for n in range(16)])
dip(F, 'dsw2', 0x70, 0x03, (1, 2, 3)); dip(F, 'dsw2', 0x70, 0x0C, (4, 8, 12))
dip(F, 'dsw2', 0x70, 0x10, (0,)); dip(F, 'dsw2', 0x70, 0x20, (0,)); dip(F, 'dsw2', 0x70, 0x80, (0x80,))
open(f'{D}/switch_runs.list', 'w').write('\n'.join(runs) + '\n'); print(len(runs), 'switch runs')
