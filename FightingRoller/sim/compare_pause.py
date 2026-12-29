#!/usr/bin/env python3
"""compare_pause.py <run without pauses> <run with pauses>

The same play without and with random pauses (tb: pauses=<number>). The pictures that stand still are
left out by tb. The rest, the memory at each picture's end and the writes must be the same, in order."""
import glob, sys
a, b = sys.argv[1:3]
for kind, name in (('.ppm', 'pictures'), ('.ram', 'memory dumps')):
    f = sorted(x[len(a):] for x in glob.glob(glob.escape(a) + '_*' + kind))
    print(sum(open(a + x, 'rb').read() == open(b + x, 'rb').read() for x in f), 'of', len(f), name, 'equal')
A, B = ([l.split(' ', 1)[1] for l in open(x + '.log')] for x in (a, b))
n = min(len(A), len(B)); same = next((i for i in range(n) if A[i] != B[i]), n)
print(same, 'of', len(A), 'writes equal, in order; with pauses', len(B))
