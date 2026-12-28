#!/usr/bin/env python3
"""mkpause.py <first picture> <last picture> <picture whose end must be paused, or 0> [seed [number]]: 100 pauses for tb pauses=
A line is "k d k2 d2" (see tb.cpp). k counts every interrupt, those in the pauses too."""
import random, sys
PIC = 320 * 264 * 8
first, last, must = map(int, sys.argv[1:4]); r = random.Random(int(sys.argv[4]) if len(sys.argv) > 4 else 5)
N = 100
# begin, end, both: the pause changes within 2 clocks of an interrupt. short: over before the next interrupt, nothing may happen
kinds = ['any'] * 50 + ['begin'] * 16 + ['end'] * 16 + ['both'] * 10 + ['short'] * 8
r.shuffle(kinds)
if len(sys.argv) > 5: N = int(sys.argv[5]); kinds = kinds[:N]
at = sorted(r.sample([a for a in range(first, last - 1) if abs(a - must) > 3], N - 1 if must else N)) + ([must] if must else [])
at.sort()
near = [-2, -1, 0, 1, 2]
rnd = lambda: r.randrange(100, PIC - 100)
held = pk = 0; out = []
for a, kind in zip(at, kinds):
    k = max(a + held, pk + 1)                            # the number of the interrupt at the end of picture a
    n = r.choice([1, 1, 2, 3, 5, 8, 13, 20, 34])
    if must and a == must: d, e = -1500, rnd() - PIC; assert k == a + held
    elif kind == 'short': n = 0; d = r.randrange(100, PIC // 2); e = d + r.randrange(1, PIC // 2 - 200)
    else:
        d = r.choice(near) if kind in ('begin', 'both') else rnd() - PIC
        e = r.choice(near) if kind in ('end', 'both') else rnd() - PIC
    k2 = k + n; out.append((k, d, k2, e))
    if kind == 'short' and a != must: pk = k + 1; continue
    # held from the first interrupt that sees the pause to the first one that doesn't
    s, t = k + (d > 0), k2 + (e > 0); held += t - s; pk = t
for o in out: print(*o)
print(f'{len(out)} pauses, {held} pictures held', file=sys.stderr)
