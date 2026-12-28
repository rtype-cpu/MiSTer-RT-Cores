#!/usr/bin/env python3
"""Compare picture streams. cmp_pix.py <reference .pix.gz> <core .pix.gz> [skip in core]"""
import gzip, sys
S = 280 * 216 * 4
a, b = gzip.open(sys.argv[1]), gzip.open(sys.argv[2])
for _ in range(int(sys.argv[3]) if len(sys.argv) > 3 else 0): b.read(S)
n = eq = 0; bad = []
strip = bytes([255])
while True:
    try: x, y = a.read(S), b.read(S)
    except EOFError: break
    if len(x) < S or len(y) < S: break
    n += 1
    if x == y: eq += 1; continue
    x, y = (bytearray(q) for q in (x, y)); x[3::4] = y[3::4] = strip * (S // 4)
    if x == y: eq += 1
    else: bad.append((n, sum(x[i:i+4] != y[i:i+4] for i in range(0, S, 4))))
print(f"{eq} of {n} pictures equal"); print(bad[:40])
