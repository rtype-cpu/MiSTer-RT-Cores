#!/usr/bin/env python3
"""Makes rtl/vega_colors.vh from the resistors behind the two 7407 (Olympia, Vega
schematic, sheet 1). Each gun has 1K to the supply; light = pulled low.
R, V, B through 220 ohm, orange through the red line and 470 ohm to green,
brown 470 to red and 560 (R61) to green, grey 680 (R55) to red, 470 to green and blue."""
import re, sys

def volts(o, brown, vol, rs):
    r, v, b, orange, br, gr = [o >> k & 1 for k in (5, 4, 3, 2, 1, 0)]
    g = [0.0, 0.0, 0.0]
    if not (r and orange): g[0] += 1/220
    if not v: g[1] += 1/220
    if not b: g[2] += 1/220
    if not orange: g[1] += 1/470
    if br: g[0] += 1/470; g[1] += 1/brown
    if gr: g[0] += 1/680; g[1] += 1/470; g[2] += 1/470
    vs = 5.0
    for _ in range(15):
        u = [(vs/1e3 + vol*x)/(1/1e3 + x) for x in g]
        vs = 5 - rs*sum((vs - y)/1e3 for y in u)
    return u

def colour(o, brown, p): return [min(255, max(0, (p[0] - y)*p[1])) for y in volts(o, brown, p[2], p[3])]

if __name__ == '__main__':
    # level from the voltage: 0 at 2.6 V, 157 steps for a volt; 0.2 V left at a closed 7407,
    # 47 ohm in the supply
    print('// made by tools/vega_colors.py: {R, V, B, orange (active low), brown, grey (active high)} -> 24 bits')
    print('// Brown to green is R61 = 560 ohm on the schematic (sheet 1).')
    print('\tcase (out)')
    for o in range(64): print("\t\t6'd%d: col <= 24'h%02X%02X%02X;" % (o, *(round(x) for x in colour(o, 560, (2.6, 157, .2, 47)))))
    print('\tendcase')
