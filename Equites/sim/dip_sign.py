#!/usr/bin/env python3
"""Did the game take a switch value?   usage: dip_sign.py <folder with the default switches> <folder with others>
Both have the same buttons pressed. Prints the first hardware write that the switch changed and the work RAM bytes that
differ at the end, for the core and for MAME: the switch works when both show the same change."""
import sys
import gzip
def w(f):
    return [(int(p[0]), p[1], p[2], p[3]) for p in map(str.split, gzip.open(f + ".gz", "rt"))]
def r(f): return open(f, 'rb').read()
res = []
for a, b in (('wr.txt', 'ram.bin'), ('mame_wr.txt', 'mame_ram.bin')):
    x, y = w(f'{sys.argv[1]}/{a}'), w(f'{sys.argv[2]}/{a}'); s = 'no write differs'; f = 0
    for p, q in zip(x, y):
        if p[1:] != q[1:]: s = f'{p[1]}={p[3]} becomes {q[1]}={q[3]}'; f = q[0]; break
    p, q = r(f'{sys.argv[1]}/{b}'), r(f'{sys.argv[2]}/{b}')
    res.append((s, {i: (p[i], q[i]) for i in range(4096) if p[i] != q[i]}, f))
(s, a, f), (t, b, g) = res
print('same first write' if s == t else 'FIRST WRITE DIFFERS', f'picture {f}/{g}:', s, '' if s == t else 'mame ' + t, '| work RAM bytes changed', len(a), len(b), 'the same' if a == b else f'not all the same ({len(set(a.items()) & set(b.items()))} are)',
      ' '.join(f'{i:03X}:{o:02X}>{n:02X}' for i, (o, n) in sorted(a.items())[:12]))
