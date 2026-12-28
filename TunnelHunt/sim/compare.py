"""compare.py core.log mame.log: do both programs write the same values in the same order?
For each register the values are compared as a list, without time. 2000 (watchdog) and 2400 (interrupt
answer) are left out, a program that waits writes them as often as it has time."""
import sys, collections
def load(f):
    d = collections.defaultdict(list); fr = 0
    for l in open(f):
        q = l.split()
        if len(q) < 4 or len(q[-1]) != 3 - 1 or not l.endswith('\n'): continue
        n, a, v = q[0], q[-2], q[-1]; fr = int(n)
        if a not in ('2000', '2400') and int(a, 16) >= 0x1000: d[a].append((int(n), v))
    return d, fr
(a, na), (b, nb) = load(sys.argv[1]), load(sys.argv[2]); same = 0; bad = []; end = 0
names = [('picture', 0x1000, 0x1dff), ('texts', 0x1e00, 0x1fff), ('motion object', 0x2c00, 0x2fff), ('output', 0x2800, 0x2bff), ('sound', 0x3000, 0x4fff)]
tot = collections.Counter(); lost = collections.Counter(); nl = 0
# A picture of the core is 64 processor cycles shorter than MAME's (60.11 Hz, not 60). Now and then the
# main loop ends just before the interrupt in one and just after it in the other. Then that picture has no new
# values in one of them. Such writes are counted apart: afterwards both lists have to go on equally.
def skip(x, y, i, j):
    best = None
    for k in range(1, 40):
        for p, q in ((i + k, j), (i, j + k)):
            m = min(6, len(x) - p, len(y) - q)
            if m > 0 and all(x[p + z][1] == y[q + z][1] for z in range(m)) and abs(x[p][0] - y[q][0]) <= 2: return p, q
for r in sorted(set(a) | set(b)):
    x, y = a[r], b[r]; g = next(k for k, lo, hi in names if lo <= int(r, 16) <= hi); i = j = 0
    while i < len(x) and j < len(y):
        if x[i][1] == y[j][1]: i += 1; j += 1; tot[g] += 1; same += 1; continue
        n = skip(x, y, i, j)
        if not n:
            if min(len(x) - i, len(y) - j) > 6: bad.append((x[i][0], y[j][0], r, i, x[i][1], y[j][1]))
            break
        for z in range(i, n[0]): lost[x[z][0]] += 1
        for z in range(j, n[1]): lost[y[z][0]] += 1
        i, j = n
print('frames', na + 1, nb + 1, 'registers', len(set(a) | set(b)), 'equal writes', same, dict(tot), 'registers that differ', len(bad))
if lost: print('writes in one of them only:', sum(lost.values()), 'around frames', sorted(lost))
for q in sorted(bad)[:12]: print('  core frame %d, MAME frame %d, %s write %d: %s / %s' % q)
