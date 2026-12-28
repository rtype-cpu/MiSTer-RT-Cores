#!/usr/bin/env python3
"""Checks Flip Screen while a game runs.   usage: flip_check.py write <pipe> <out>   or   flip_check.py compare <out without> <out with flips>
Each picture has to be the one of the run without flips, upright or turned by 180 degrees; one that is both was drawn during the change."""
import sys, hashlib
if sys.argv[1] == 'write':
    f = open(sys.argv[2], 'rb'); o = open(sys.argv[3], 'w'); N = 256 * 208 * 3; H = lambda b: hashlib.md5(b).hexdigest()
    while len(b := f.read(N)) == N:
        r = bytearray(N)
        for c in range(3): r[c::3] = b[c::3][::-1]
        o.write(H(b) + ' ' + H(r) + '\n')
else:
    a = [l.split()[0] for l in open(sys.argv[2])]; b = [l.split() for l in open(sys.argv[3])]; n = min(len(a), len(b))
    k = ['s' if a[i] == b[i][0] == b[i][1] else 'u' if a[i] == b[i][0] else 't' if a[i] == b[i][1] else '-' for i in range(n)]
    seq = [x for x in k if x in 'ut']; ch = sum(x != y for x, y in zip(seq, seq[1:]))
    print(f'{n} pictures: upright {k.count("u")}, turned {k.count("t")}, neither {k.count("-")} at {[i + 1 for i in range(n) if k[i] == "-"][:20]}, changes {ch}')
