#!/usr/bin/env python3
"""turned.py <prefix> <prefix with turn=1> : is every picture the other one turned by 180 degrees?"""
import sys, numpy as np
def load(p): return np.memmap(p + '.raw', np.uint8, 'r').reshape(-1, 224, 256), np.loadtxt(p + '.idx', int, ndmin=1)
a, ia = load(sys.argv[1]); b, ib = load(sys.argv[2]); n = min(len(ia), len(ib)); ok = mid = 0; bad = []
B = lambda i: b[ib[i]][::-1, ::-1]
for i in range(2, n - 1):
    d = a[ia[i]] != B(i)
    if not d.any(): ok += 1; continue
    # a change while the beam runs is seen in one and not yet in the other: dots of the picture before or after are right
    r = int((d & (a[ia[i]] != B(i - 1)) & (a[ia[i]] != B(i + 1)) & (B(i) != a[ia[i - 1]]) & (B(i) != a[ia[i + 1]])).sum())
    if r: bad.append((i, r))
    else: mid += 1
print(f'{n - 3} frames, {ok} equal when turned, {mid} caught while changing, {len(bad)} other: {bad[:20]}')
