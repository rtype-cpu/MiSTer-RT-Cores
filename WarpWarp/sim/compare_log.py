#!/usr/bin/env python3
"""Compares the register writes of tb (log=1 align=1) with those of mame_frames.lua.

    compare_log.py <tb.log> <mame.log>

Shows how many writes agree in order, address and value, and how far apart in
CPU clocks they are.
"""
import collections, sys
a, b = ([l.split() for l in open(f).read().split('\n')[:-1]] for f in sys.argv[1:3])
end = min(int(a[-1][0]), int(b[-1][0])) if a and b else 0
a, b = ([l for l in x if len(l) == 3 and int(l[0]) < end - 100] for x in (a, b))
n = min(len(a), len(b))
first = next((i for i in range(n) if a[i][1:] != b[i][1:]), None)
m = n if first is None else first
d = collections.Counter(int(x[0]) - int(y[0]) for x, y in zip(a[:m], b[:m]))
print(f'{end / 2048000:.1f} s, writes tb {len(a)} mame {len(b)}, same order and values: {"all" if first is None and len(a) == len(b) else m}')
print('  clocks apart: ' + ', '.join(f'{k}: {v}' for k, v in sorted(d.items(), key=lambda i: -i[1])[:10]))
if first is not None: print(f'  first difference at write {first}: tb {a[first]} mame {b[first]}')
