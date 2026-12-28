#!/usr/bin/env python3
"""effect.py <run> ... : what a switch changes: the core's memory of a run against the run "all" """
import sys, numpy as np
L = lambda n: np.memmap(f'out/eff/{n}.ram', np.uint8, 'r').reshape(-1, 0x1800)
name = lambda x: '%04x' % (x + (0x5000 if x < 0x800 else 0x7800 if x < 0x1000 else 0x8000))
for n in sys.argv[2:]:
    a, b = L(sys.argv[1]), L(n); m = min(len(a), len(b)); d = a[:m] != b[:m]; d[:, 0x700:0x800] = False
    f = np.nonzero(d.any(1))[0]; e = b[m - 1]; c = d.sum(0); t = np.argsort(-c)[:8]
    print(n, 'frames different', len(f), 'first', f[:1], 'bytes', *(f'{name(x)}:{c[x]}({a[m-1][x]:02x}>{e[x]:02x})' for x in t if c[x]), f'credit {e[0x42f]:x}{e[0x42e]:02x}')
