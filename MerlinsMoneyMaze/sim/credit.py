#!/usr/bin/env python3
"""credit.py <prefix> : credit (542E, 542F), pots and slots as they change, from a saved .ram"""
import sys, numpy as np
r = np.memmap(sys.argv[1] + '.ram', np.uint8, 'r').reshape(-1, 0x1800); o = None
for i, x in enumerate(r):
    n = (x[0x42f], x[0x42e], x[0x16bf], x[0x16be], x[0x16c2])
    if n != o: print(f"{i}: credit in 10p {n[0]:x}{n[1]:02x} slots {n[2]&15:04b} pay {n[3]&15:04b} play {n[4]}"); o = n
