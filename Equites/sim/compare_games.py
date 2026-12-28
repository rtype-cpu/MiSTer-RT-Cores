#!/usr/bin/env python3
"""Compares every picture of the whole board with MAME's.
usage: compare_games.py <folder with mame.txt and core.txt> ...
A picture counts as equal when MAME shows the same one at most WIN frames away.
Pictures without any change since the last one count too, but are also listed apart."""
import os, sys
WIN = 12
BOOT = 260
for d in sys.argv[1:]:
    m, c = (open(f'{d}/{n}.txt').read().split() for n in ('mame', 'core'))
    pos = {}
    for i, h in enumerate(m): pos.setdefault(h, []).append(i)
    ok = same = new = newok = 0; miss = []; shift = {}
    last = None; off = 0
    for i, h in enumerate(c):
        q = [p - i for p in pos.get(h, []) if abs(p - i) <= WIN]
        fresh = h != last; new += fresh; last = h
        if q:
            ok += 1; newok += fresh; same += 0 in q
            off = min(q, key=lambda x: (abs(x - off), abs(x)))
            shift[off] = shift.get(off, 0) + 1
        else: miss.append(i + 1)
    print(f'{d}: {ok} of {len(c)} pictures equal ({same} on the same frame), {newok} of {new} changed pictures; shifts {dict(sorted(shift.items()))}')
    if miss and os.path.exists(f'{d}/miss/near.txt'):
        n = [list(map(int, l.split())) for l in open(f'{d}/miss/near.txt')]
        late = [x for x in n if x[0] > BOOT]
        print(f'   start-up (to frame {BOOT}): {len(n) - len(late)} differ. After it: {len(late)}, most pixels {max((x[2] for x in late), default=0)}')
        print('   frame:pixels', *(f'{x[0]}:{x[2]}' for x in late[:14]))
    elif miss: print('   not found:', miss[:12], '... last', miss[-1])
