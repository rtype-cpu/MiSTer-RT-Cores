#!/usr/bin/env python3
"""coins.py <script> <ram.gz>...: credits for every press of a coin button (from the memory of the game, 4058)"""
import gzip, sys
from collections import defaultdict
ev = [l.split() for l in open(sys.argv[1])]; st = {'joy1': 0, 'joy2': 0}; pr = []; on = {}
for f, n, v in ev:
    f, v = int(f), int(v)
    if n not in st: continue
    for b in (256, 512):
        k = (n, b)
        if v & b and not st[n] & b: on[k] = f
        if not v & b and st[n] & b: pr.append((on[k], f - on[k], n[3] + '/' + str(b // 256)))
    st[n] = v
pr.sort()
for x in sys.argv[2:]:
    r = gzip.open(x).read(); c = [r[f * 5120 + 0x58] for f in range(len(r) // 5120)]; bcd = lambda q: (q >> 4) * 10 + (q & 15)
    t = sorted({p[0] for p in pr}); out = defaultdict(list)
    for i, f in enumerate(t):
        e = t[i + 1] if i + 1 < len(t) else len(c)
        g = [p for p in pr if p[0] == f]; out['+'.join(p[2] for p in g)].append('%.2fs:%+d' % (g[0][1] / 61.035, sum((lambda q: q if q > 0 else 0)(bcd(c[k]) - bcd(c[k - 1])) for k in range(f, min(e, len(c))))))
    print(x, 'last', '%02x' % c[-1]); [print('  pad/coin', k, *v) for k, v in out.items()]
