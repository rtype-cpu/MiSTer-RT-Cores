#!/usr/bin/env python3
"""Compare two event logs. cmp_ev.py <reference .ev[.gz]> <core .ev>"""
import gzip, sys
def load(n):
    r = {k: [] for k in 'WRISQF'}
    for l in (gzip.open if n.endswith('.gz') else open)(n, 'rt'):
        p = l.split()
        if len(p) > 2 and p[1] in r: r[p[1]].append((int(p[0]), ' '.join(p[2:])))
    return r
a, b = load(sys.argv[1]), load(sys.argv[2])
end = b['F'][-1][0]
for k, name in (('W', 'main writes'), ('R', 'video chip reads'), ('I', 'input changes'), ('S', 'sound CPU writes'), ('Q', 'sound CPU reads')):
    x, y = [e for e in a[k] if e[0] < end - 5000], b[k]
    n = 0
    while n < min(len(x), len(y)) and x[n][1] == y[n][1]: n += 1
    d = [y[i][0] - x[i][0] for i in range(n)]
    same = n >= len(x) or n >= len(y) and len(x) - n < 50
    if not same and k == 'W':
        # an interrupt one instruction earlier or later swaps writes of the two programs: look at each chip
        P = {'port 1': '1', 'port 2': '2', 'video chip IC28': '45', 'video chip IC29': '67'}
        for q, c in P.items():
            u, w = [e[1] for e in x if e[1][0] in c], [e[1] for e in y if e[1][0] in c]
            m = min(len(u), len(w)); g = next((i for i in range(m) if u[i] != w[i]), m)
            print(f"   {q}: {len(u)} / {len(w)}, " + ("all equal" if g == m and abs(len(u) - len(w)) < 50 else f"equal up to {g}"))
    print(f"{name}: {len(x)} / {len(y)}, equal up to {n}" + (" (all)" if same else f", at {x[n][0] / 10.816e6:.4f} s") +
          (f", time offset {min(d)}..{max(d)} ticks" if d else ""))
    if not same: print("   ref ", x[max(0, n-3):n+4], "\n   core", y[max(0, n-3):n+4])
