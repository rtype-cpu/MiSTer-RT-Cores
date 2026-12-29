#!/usr/bin/env python3
"""compare_ticks.py <capture folder> <simulation prefix>

The sound chips' registers at every sound interrupt (240 a second), core against MAME.
The sound program writes all of them in each interrupt, but works the notes out in a loop
of its own beside it. Whether that loop is done before or after an interrupt hangs on a few
microseconds, so a note can start one interrupt (4 ms) earlier or later without a fault in
the core. Such ticks are counted apart from the equal ones; the rest is a real difference."""
import sys
import numpy as np
def ticks(f):
    r = np.zeros((3, 16), np.uint8); out = {}
    for l in open(f):
        t = l.split()
        if len(t) == 3 and t[1][:2] == 'ay':
            r[int(t[1][2])][int(t[1][3:], 16)] = int(t[2], 16); out[int(float(t[0]) * 240)] = r.copy()
    n = max(out); a = np.zeros((n + 1, 48), np.uint8); last = np.zeros(48, np.uint8)
    for i in range(n + 1):
        if i in out: last = out[i].reshape(48)
        a[i] = last
    return a
a, b = ticks(sys.argv[1] + '/writes.txt'), ticks(sys.argv[2] + '.log')
n = min(len(a), len(b)) - 1; a, b = a[:n], b[:n]
eq = a == b
near = eq.copy(); near[1:] |= b[1:] == a[:-1]; near[:-1] |= b[:-1] == a[1:]
one = near.all(1) & ~eq.all(1); bad = ~near.all(1)
print(f'  sound registers: {int(eq.all(1).sum())} of {n} interrupts equal, {int(one.sum())} one interrupt early or late, {int(bad.sum())} different')
if bad.any():
    t = np.flatnonzero(bad); regs = sorted({f'ay{i // 16}r{i % 16}' for i in np.flatnonzero((~near).any(0))})
    print('    different from %.3f s to %.3f s in %s' % (t[0] / 240, t[-1] / 240, ' '.join(regs)))
