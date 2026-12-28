#!/usr/bin/env python3
"""at which score each bonus came (sound 1A in the write logs), MAME and core"""
import os, sys
W = sys.argv[1]; F = 474 * 262 / 7.5e6; B1 = [10, 20, 30, 40, 50, 60, 70, None]; B2 = [30, 40, 100, None]; bad = open_ = 0
def at(f):
    r = []
    for l in open(f):
        l = l.split()
        if len(l) == 3 and l[1] == 'sound' and l[2] == '1A' and float(l[0]) / F > 1290: r.append(min(190, 10 * int((float(l[0]) / F - 1286) // 6)))
    return r
for s in ('joyfulr', 'mnchmobl'):
    print(s)
    for n in range(12):
        k = 'bonus_%x' % n; d = {l.split()[1]: int(l.split()[2], 16) for l in open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'scripts', k + '.txt')) if l.startswith('0 ')}; x, y = d['dsw1'] >> 5, d['dsw2']; again = y >> 7
        want = []; t = B1[x]
        while t is not None and t<= 170:
            want.append(t)
            if B2[y & 3] is None or (len(want) == 2 and not again): break
            t += B2[y & 3]
        m = at(W + f'/mame/{s}/{k}/writes.txt'); g = W + f'/sim/{s}/{k}.done'; c = at(g[:-5] + '.log') if os.path.exists(g) else None; bad += m != want or (c is not None and c != m); open_ += c is None
        print(f"  {k} DSW1 {d['dsw1']:02X} DSW2 {y:02X}: 1st {B1[x]}, 2nd +{B2[y & 3]}, again {again} | expected at (thousand) {want} | MAME {m} | core {'not finished' if c is None else c}")
print('not as expected or not alike:', bad, '; not finished:', open_)
