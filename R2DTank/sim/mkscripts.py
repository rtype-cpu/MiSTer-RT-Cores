#!/usr/bin/env python3
"""mkscripts.py: writes scripts/<name>.txt, the test runs. Values are what the 6809
sees (0 = pressed). In MAME the stick is read as switch set C while the game
starts, so <name>.mame.txt holds the stick at that value until frame 575."""
import os, random
D = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'scripts'); os.makedirs(D, exist_ok=True)
P1 = {'l': 0x04, 'r': 0x08, 'u': 0x40, 'd': 0x80}; P2 = {'r': 0x01, 'l': 0x02, 'd': 0x10, 'u': 0x20}
def run(name, last, dswa=0x2f, dswb=0, dswc=0xff, coins=1, start=0x20, table=False, seed=None):
    random.seed(seed or name); o = [(0, 'dswa', dswa), (0, 'dswb', dswb)]; f = 620
    for i in range(coins): o += [(f, 'in0', 0xfe), (f + 8, 'in0', 0xff)]; f += 45
    o += [(f + 20, 'in0', 0xff ^ start), (f + 40, 'in0', 0xff)]; f += 180
    while f < last:
        k = random.choice('lrud'); v = 0xff ^ P1[k] ^ (P2[random.choice('lrud')] if table else 0); n = random.randint(12, 60); o.append((f, 'in1', v))
        g = f + 3
        while g + 14 < f + n:
            o += [(g, 'in0', 0xe7 if table else 0xf7), (g + 6, 'in0', 0xff)]; g += random.randint(12, 24)
        f += n
    save(name, o, dswc)
def save(name, o, dswc=0xff):
    w = lambda n, q: open(os.path.join(D, n), 'w').write(''.join(f'{a} {b} 0x{c:02X}\n' for a, b, c in sorted(q, key=lambda t: t[0])))
    w(name + '.txt', o + [(0, 'dswc', dswc)]); w(name + '.mame.txt', o + [(0, 'in1', dswc), (575, 'in1', 0xff)])
save('demo', [(0, 'dswa', 0x2f)])
run('play', 5200)
run('two', 5200, dswa=0x0f, coins=2, start=0x40, table=True)
run('dip1', 1700, dswa=0x77, coins=2)                      # 2 coins 1 play, 4 lives, 5000
run('dip2', 1700, dswa=0xa8, coins=1, start=0x40)          # 1 coin 2 plays, bits 0-2 on, two players at an upright
run('dip3', 1700, dswa=0xef, coins=0)                      # free play
run('dip4', 2600, dswa=0x0e, coins=2, start=0x40, table=True, dswc=0xfe)   # both flip switches
run('dip5', 1700, dswc=0x0f, dswb=0x21)
run('dip6', 1700, dswc=0x5f, dswb=0xef)
run('dip7', 1700, dswc=0xa0, dswb=0x78, dswa=0x2b)
o, f = [(0, 'dswa', 0x2f)], 700                            # coins held 0.1, 0.5 and 2 s, both slots; service; both slots at once
for v in (0xfe, 0xfd):
    for n in (6, 28, 113): o += [(f, 'in0', v), (f + n, 'in0', 0xff)]; f += n + 60
o += [(f, 'in0', 0xfc), (f + 10, 'in0', 0xff), (f + 80, 'in0', 0xfb), (f + 180, 'in0', 0xff)]
save('coin', o)
hold = o
o, f = [(0, 'dswa', 0x2f)], 700                            # the same presses, 0.1 s each, for the core with short=1
for v in (0xfe, 0xfd):
    for n in (6, 28, 113): o += [(f, 'in0', v), (f + 6, 'in0', 0xff)]; f += n + 60
o += [(f, 'in0', 0xfc), (f + 6, 'in0', 0xff)]
save('short', o); save('held', [t for t in hold if t[0] < f + 70])
for s, v in (('coin1', 0xfe), ('coin2', 0xfd)):             # one slot, held 0.02, 0.04, 0.1, 0.5, 1 and 2 s, for the core with short=1
    o, f = [(0, 'dswa', 0x2f)], 700
    for n in (1, 2, 6, 28, 56, 113): o += [(f, 'in0', v), (f + n, 'in0', 0xff)]; f += n + 60
    save(s, o)
random.seed('service')
o = [(0, 'dswa', 0x2f), (620, 'in0', 0xfe), (628, 'in0', 0xff), (690, 'in0', 0xdf), (710, 'in0', 0xff)]
for a in (1150, 1400): o += [(a, 'in0', 0xfb), (a + 90, 'in0', 0xff)]          # service held in the game
save('service', o)
for i in range(16): save(f'pos{i:X}', [(0, 'dswa', 0x2f), (0, 'dswb', i * 17)])
