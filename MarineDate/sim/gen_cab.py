#!/usr/bin/env python3
"""the timed input script for the cab, as play/cab.txt for the simulation (own timing, 59.56 pictures a second)"""
K = dict(right=1, left=2, down=4, up=8, ink=16, start1=32, start2=64, coin1=128, coin2=256)
S = [(5, 'coin1', .1), (6.5, 'coin2', 1.5), (10, 'start1', .1),
     (15, 'up', 1), (18, 'right', 1), (21, 'down', .5), (24, 'left', .5), (27, 'ink', .1),
     (30, 'up', .5), (33, 'right', .1), (36, 'right', 1.5), (40, 'down', 1), (43, 'ink', .1),
     (47, 'up', 1), (50, 'left', 1), (53, 'down', 1), (56, 'right', 1), (59, 'up', .3), (62, 'right', 2), (66, 'down', 2),
     (70, 'left', 2), (74, 'up', 2), (78, 'right', 1), (82, 'down', 1), (86, 'up', 1), (90, 'right', 2)]
ev = []
for t, k, l in S: ev += [(round(t*59.56), 'joy', K[k]), (round((t+l)*59.56), 'joy', 0)]
open('play/cab.txt', 'w').write(''.join('%d %s %d\n' % e for e in ev))
