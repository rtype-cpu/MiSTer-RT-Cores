#!/usr/bin/env python3
"""board_run.py <simulation folder> [MAME folder]: how the program runs with the times of the board.
Passes of the main loop for each picture and the numbers of sound writes."""
import sys
from bisect import bisect
from collections import Counter
def log(d):
    f, w = [], []
    for l in open(d + '/log.txt'):
        t = l.split()
        if t[0] == 'F': f.append(int(t[1]))
        elif t[0] == 'm': w.append((int(t[1]), t[2], t[3]))
    return f, w
for d in sys.argv[1:]:
    f, w = log(d); c = Counter(bisect(f, x[0]) for x in w if x[1] == '9000'); n = [c[i] for i in range(60, len(f))]
    print(d, len(f), 'pictures of', round((f[-1] - f[60]) / (len(f) - 61), 1), 'cycles; main loop passes in a picture', dict(Counter(n)), '; organ notes', sum(x[1] == 'a800' for x in w), '; tone writes', sum(x[1] == 'a000' for x in w), '; question bytes', sum(x[1] == 'c000' for x in w))
