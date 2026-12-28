"""cmp_snd.py <MAME log.txt> <our snd.txt>: every write of the sound program to converters, timer chips and answer latch, in order and time"""
import sys, collections, numpy as np
C = 14.31818
def rd(p):
    d, q = collections.defaultdict(list), []
    F = []
    for l in open(p):
        t = l.split()
        if t[0] == 'd' and len(t) == 5: d['converter ' + t[2]].append((int(t[1]), t[3], t[4]))
        elif t[0] == 'p' and len(t) == 5:
            a, v, k = int(t[2], 16), int(t[3], 16), int(t[4], 16); v &= k
            q.append((int(t[1]), '%04x' % a, '%x' % v))
        elif t[0] == 'F': F.append(int(t[1]))
    for x in q: d[{0x10: 'latches 10xx', 0x11: 'timer chips 1, 2', 0x12: 'timer chip 3', 0x13: 'registers of the 80186'}[int(x[1], 16) >> 8]].append(x)
    return d, F
m, F = rd(sys.argv[1]); o, _ = rd(sys.argv[2]); tot = eq = T = 0
import bisect
for k in sorted(set(m) | set(o)):
    a, b = m[k], o[k]; n = min(len(a), len(b)); s = next((i for i in range(n) if a[i][1:] != b[i][1:]), n); same = sum(a[i][1:] == b[i][1:] for i in range(n))
    sm = next((i for i in range(n) if a[i][2] != b[i][2]), n)
    dt = np.array([b[i][0] - a[i][0] for i in range(s)] or [0]) / C
    print(f'{k}: MAME {len(a)}, ours {len(b)}; equal in order {s} of {max(len(a), len(b))}, equal at the same place {same}; values alone equal {sm}; ours later by us: median {np.median(dt):.0f}, {dt.min():.0f} to {dt.max():.0f}')
    if s < max(len(a), len(b)): print('    first difference: picture', '%.1f' % (bisect.bisect(F, (a[s] if s < len(a) else b[s])[0])), 'MAME', a[max(0, s-1):s+3], 'ours', b[max(0, s-1):s+3])
    tot += max(len(a), len(b)); eq += s
print(f'total: {eq} of {tot} equal in order')
# is every converter busy in the same seconds?
E_ = max(F)
for k in sorted(m):
    h = lambda x: np.histogram([i[0] for i in x], bins=np.arange(0, E_ + 14318181, 14318181))[0]
    x, y = h(m[k]), h(o[k]); print(k, 'writes for each second, MAME/ours:', ' '.join(f'{i}/{j}' for i, j in zip(x, y)))
