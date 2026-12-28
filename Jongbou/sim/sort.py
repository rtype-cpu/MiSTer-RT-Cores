#!/usr/bin/env python3
"""sort.py <tb prefix> <mame prefix> : every unequal picture sorted by its cause.
The second picture circuit (top.sv) draws from a copy of the memory made at the start of the blanking, as MAME does.
If its picture is MAME's, the memory was changed while the first one drew."""
import sys, gzip, hashlib
import numpy as np
A, B = sys.argv[1:3]; Z = 224 * 256; R = 0x3000
h = lambda b: hashlib.md5(b).digest()
def core(p, i):
    f = gzip.open(p); o = []
    while len(d := f.read(Z * 2)) == Z * 2: o.append(h(d))
    return [o[k] for k in np.loadtxt(i, int)]
def mame(p):
    f = gzip.open(p + '.raw.gz'); o = []
    while len(d := f.read(Z * 4)) == Z * 4:
        x = np.frombuffer(d, '<u4'); o.append(h((x >> 12 & 0xF00 | x >> 8 & 0xF0 | x >> 4 & 0xF).astype('<u2').tobytes()))
    return [o[k] for k in np.loadtxt(p + '.idx', int)]
def ram(p):
    f = gzip.open(p + '.ram.gz'); o = []
    while len(d := f.read(R)) == R: o.append((d[:0x2000], d[0x2000:0x2F00]))
    return o
a, s, b = core(A + '.raw.gz', A + '.idx'), core(A + '.snap.gz', A + '.sidx'), mame(B)
def best(x): return max(range(-3, 4), key=lambda d: sum(x[i] == b[i + d] for i in range(4, len(x) - 4)))
o, q = best(a), best(s); n = [i for i in range(1, len(a)) if 1 <= i + o < len(b) and 1 <= i + q < len(b)]
eq = [i for i in n if a[i] == b[i + o]]; ne = [i for i in n if a[i] != b[i + o]]
one = [i for i in ne if s[i] == b[i + q]]; rest = [i for i in ne if s[i] != b[i + q]]
print(f'  {len(n)} pictures: equal {len(eq)}, unequal {len(ne)}: changed while drawn {len(one)}, other {len(rest)} {rest[:20]}')
print(f'  second picture circuit: equal {sum(s[i] == b[i + q] for i in n)} of {len(n)} (offsets {o}, {q})')
if rest:
    x, y = ram(A), ram(B)
    for i in rest[:20]:
        print('   ', i, 'sprite memory unequal bytes around it', [sum(u != v for u, v in zip(x[k][0], y[k][0])) for k in range(i - 2, i + 2)], 'work', [sum(u != v for u, v in zip(x[k][1], y[k][1])) for k in range(i - 2, i + 2)])
