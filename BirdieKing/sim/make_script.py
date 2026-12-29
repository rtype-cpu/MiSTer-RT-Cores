#!/usr/bin/env python3
"""Writes an input script for tb and mame_capture.lua: coin, start, then trackball swings.

    make_script.py <file> [coin frame] [start frame] [frames] [players]
"""
import math, sys
name = sys.argv[1]
coin, start, frames, players = [int(a) for a in sys.argv[2:]] + [300, 400, 3600, 1][len(sys.argv) - 2:]
ev = []
for p in range(players):
    ev += [(coin + p * 30, 'in0', 1), (coin + p * 30 + 6, 'in0', 0)]
ev += [(start, 'in1', players), (start + 6, 'in1', 0)]
x = y = 0
# Every 200 frames: aim a little sideways, then one fast push forward.
for f in range(start + 60, frames):
    k = (f - start) % 200
    dx = dy = 0
    if 40 <= k < 80: dx = 1 if (f - start) // 200 % 2 else -1
    if 120 <= k < 128: dy = 4 + 6 * ((f - start) // 200 % 4)
    if dx or dy:
        x = (x + dx) & 255; y = (y + dy) & 255
        ev += [(f, n + str(p), v) for p in range(2) for n, v in (('x', x), ('y', y))]
open(name, 'w', newline='\n').write(''.join('%d %s %d\n' % e for e in sorted(ev, key=lambda e: e[0])))
