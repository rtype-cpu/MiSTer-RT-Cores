#!/usr/bin/env python3
"""sign.py <tb prefix> <set>: what the program of the running core made of the switches, from its memory and its writes"""
import sys, numpy as np
p, st = sys.argv[1:3]; ram = np.memmap(p + '.ram', np.uint8, 'r').reshape(-1, 0x3c00); g = lambda a: ram[:, a - 0xc400]
c = g(0xedc0).astype(int); print('sign: credits ' + ', '.join(f'{c[i]} at {i}' for i in range(1, len(c)) if c[i] != c[i - 1]) + f'; difficulty {g(0xedc5)[200]}', end='')
f = a = keys = 0; fl = []
for l in open(p + '.log'):
    q = l.split(); v = int(q[3], 16)
    if q[1] == 'frame': f = int(q[2], 16)
    elif q[1] == 'ym':
        if int(q[2], 16) == 0: a = v
        elif a == 0x28 and v & 0xf0: keys += 1
    elif q[2] == 'c014' and f > 30:
        b = v >> 7 if st.startswith('gundealrbl') else v & 1
        if not fl or fl[-1] != b: fl.append(b)
pl = g(0xed6e).astype(int); print(f'; flip register {fl[0] if fl else None}, changes {max(len(fl) - 1, 0)}; changes of player {int((np.diff(pl) != 0).sum())}; notes started {keys}')
