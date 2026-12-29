#!/usr/bin/env python3
"""Compares port writes and collision reads of a tb run with a MAME capture.

    compare_log.py <tb prefix> <mame prefix>

The writes must have the same order and values. The two halves that work side by side are compared on
their own, as their order can differ by chance: ports of the main board and of the Birdie King 3 sub board
(.log), first and second sound chip (.snd). The first difference ends a comparison. Clock differences are
given relative to the first write. Collision reads can differ in value without that, and are counted."""
import sys

def read(name):
    for line in open(name):
        c, *r = line.split()
        if r != [] and not (r[0] == 'W' and r[1] == '07'): yield int(c), r

def changes(log):
    """Only the writes that change a register of a sound chip, so that a waiting loop of the program doesn't count."""
    now, reg = {}, 0
    for c, r in log:
        if r[0] in ('4400', '4402'): reg = r[1]
        elif now.get(reg) != r[1]:
            now[reg] = r[1]; yield c, [reg, r[1]]

ok = True
for ext, name, mine in (('.log', 'ports', lambda r: r[1] < '20'), ('.log', 'sub board', lambda r: r[1] >= '20'),
                        ('.snd', 'sound chip 1', lambda r: r[0] < '4402'), ('.snd', 'sound chip 2', lambda r: r[0] >= '4402')):
    a, b = [[x for x in read(p + ext) if mine(x[1])] for p in sys.argv[1:3]]
    if not a and not b: continue
    if ext == '.snd':
        n = min(len(a), len(b))
        if [x[1] for x in a[:n]] != [x[1] for x in b[:n]]: a, b, name = list(changes(a)), list(changes(b)), name + ', changes only'
    n = min(len(a), len(b)); i = w = reads = same = 0; base = None; lo = hi = 0; odd = []; outside = 0
    while i < n:
        (ca, ra), (cb, rb) = a[i], b[i]
        if ra[0] == 'R' and rb[0] == 'R' and ra[1] == rb[1]:
            reads += 1; same += ra[2] == rb[2]
            if ra[1] == '07':                 # the four reads of one position: does MAME see a hit that the picture doesn't show?
                pos = sum(int(b[i + k][1][2], 16) >> 4 << 4 * k for k in range(4)) if i + 3 < len(b) else 0
                off = pos and not 2 <= pos >> 5 & 31 <= 29
            if ra[1] in ('07', '0f', '17', '1f') and off and ra[2] == '00': outside += ra[2] != rb[2]
            elif ra[2] != rb[2] and len(odd) < 5: odd.append('%d port %s: %s, MAME %s' % (ca, ra[1], ra[2], rb[2]))
        elif ra == rb: w += 1
        else: break
        if base is None: base = ca - cb
        lo, hi = min(lo, ca - cb - base), max(hi, ca - cb - base)
        i += 1
    print('%s %s: %d of %d writes equal, %d of %d reads equal (%d more: hits outside the picture, only in MAME), %.1f s, clocks %+d to %+d%s' % (
        sys.argv[1], name, w, w + (i < n), same, reads, outside, (a[i - 1][0] if i else 0) / 3e6, lo, hi, '' if i == n else ', DIFFERENT from here:'))
    for o in odd: print('   ', o)
    if i < n:
        ok = False
        for j in range(max(0, i - 2), min(n, i + 4)): print('   ', a[j][0], ' '.join(a[j][1]), '|', b[j][0], ' '.join(b[j][1]))
sys.exit(not ok)
