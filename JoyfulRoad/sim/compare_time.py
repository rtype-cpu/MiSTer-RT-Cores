#!/usr/bin/env python3
"""compare_time.py <capture folder> <simulation log>: when both write to the latch and the
sound latch, and how far apart in microseconds."""
import sys
A, B = ([l.split() for l in open(f)] for f in (sys.argv[1] + '/writes.txt', sys.argv[2]))
A, B = ([x for x in L if len(x) == 3 and x[1][:2] != 'ay'] for L in (A, B)); n = min(len(A), len(B)); d = []
for i in range(n):
    if A[i][1:] != B[i][1:]: print('first different write: number', i, A[i], B[i]); break
    d.append((float(B[i][0]) - float(A[i][0])) * 1e6)
print(len(d), 'of', n, 'writes equal; core later by %.0f to %.0f us, at the end %.0f, middle %.0f' % (min(d), max(d), d[-1], sorted(d)[len(d) // 2]))
