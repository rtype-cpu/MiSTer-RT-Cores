#!/usr/bin/env python3
"""Colour levels for rtl/video.sv: MAME's (resistor weights, full = 191) and those of the board.

Board (drawings 1 and 7 of the game board): each colour bit is an open collector 74LS17 that pulls
the node down through 100 / 270 / 470 ohm (blue 100 / 270) while the bit is 0; 100 ohm pull the node
up to 5 V. From there 100 ohm and a diode go to the monitor, taken as 75 ohm. The headlamp and the
fog come in through diodes of their own."""
R = [100, 270, 470]
def mame(res):
    g = [1 / r for r in res]; up = 1 / 100
    return [(up + g[i]) / (up + sum(g)) for i in range(len(g))]
rw, bw = mame(R), mame(R[:2]); k = 191 / max(sum(rw), sum(bw))
M3 = [int(k * sum(w for i, w in enumerate(rw) if c >> i & 1) + .5) for c in range(8)]
M2 = [int(k * sum(w for i, w in enumerate(bw) if c >> i & 1) + .5) for c in range(4)]
VOL, VD, LOAD = 0.2, 0.65, 75
def out(res, c, extra=()):
    g, i = 1 / 100, 5 / 100
    for n, r in enumerate(res):
        if not c >> n & 1: g += 1 / r; i += VOL / r
    v, rs = i / g, 1 / g + 100
    G, I = 1 / LOAD + 1 / rs, (v - VD) / rs
    for ev, er in sorted(extra, reverse=True):                 # a diode only adds when its side is higher
        if ev - VD > I / G: G += 1 / er; I += (ev - VD) / er
    return I / G
def table(res):
    lo, hi = out(res, 0), out(res, (1 << len(res)) - 1)
    return [round(191 * (out(res, c) - lo) / (hi - lo)) for c in range(1 << len(res))], lo, hi
B3, lo, hi = table(R); B2, lo2, hi2 = table(R[:2])
print('MAME  red/green', M3, 'blue', M2)
print('board red/green', B3, 'blue', B2, 'black %.2f V white %.2f V' % (lo, hi))
u = 191 / (hi - lo)
for name, er in (('headlamp, 270 ohm for three colours', 810), ('fog in the light, 270 ohm for two colours', 540)):
    print(name, 'adds', [round(u * (out(R, c, [(5, er)]) - out(R, c))) for c in range(8)])
# fog: an emitter follower on a ramp, then 47 ohm for three colours
for x in range(0, 257, 32):
    ramp = 12 - .6; ramp = (11.4 / 47e3) * (x / 6.144e6) / 0.003e-6 + .1
    print('fog x', x, 'ramp %.2f V' % ramp, 'adds', [round(u * (out(R, c, [(ramp - .65, 141)]) - out(R, c))) for c in (0, 3, 7)])
