#!/usr/bin/env python3
"""same.py <ram.gz> <ram.gz>: snapshots of two runs compared; credits and first difference"""
import gzip, sys
a, b = (gzip.open(x).read() for x in sys.argv[1:3]); n = min(len(a), len(b)) // 5120
d = [f for f in range(n) if a[f * 5120:f * 5120 + 5120] != b[f * 5120:f * 5120 + 5120]]
print(n, 'snapshots,', n - len(d), 'equal, first different', d[:3], '; credits at the end %02x %02x' % (a[(n - 1) * 5120 + 0x58], b[(n - 1) * 5120 + 0x58]))
if d: f = d[0]; print([(hex(i), a[f * 5120 + i], b[f * 5120 + i]) for i in range(5120) if a[f * 5120 + i] != b[f * 5120 + i]][:20])
