#!/usr/bin/env python3
"""compare_pauses.py <prefix without pauses> <prefix with pauses>: pictures, memory, register writes
and sound must be the same. Pictures in which a pause starts or ends are left out."""
import glob, os, sys, numpy as np
a, b = sys.argv[1:3]
for ext, name in ('ppm', 'pictures'), ('ram', 'memory'):
    files = [f for f in glob.glob(f'{a}_[0-9]*.{ext}') if os.path.exists(b + f[len(a):])]
    bad = [f[-9:-4] for f in files if open(f, 'rb').read() != open(b + f[len(a):], 'rb').read()]
    print(f'{name}: {len(files) - len(bad)} of {len(files)} equal', *bad[:20])
x, y = (open(p + '.log').read() for p in (a, b))
print(f'register writes: {x.count(chr(10))}, ' + ('all equal' if x == y else 'DIFFERENT'))
s, t = (np.fromfile(p + '.s16', '<i2') for p in (a, b))
print(f'sound samples: {len(s)}, ' + ('all equal' if len(s) == len(t) and (s == t).all() else 'DIFFERENT'))
