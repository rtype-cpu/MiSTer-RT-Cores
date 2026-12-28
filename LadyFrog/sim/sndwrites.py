"""sndwrites.py <core log> <MAME log> [from picture] : every write of the sound program to its chips, in order and time, and whether the sound goes on"""
import sys, bisect
from collections import Counter
P = 133620; F0 = int(sys.argv[3]) if len(sys.argv) > 3 else 0
rd = lambda p: [(int(t[0]), t[1], t[2], t[3]) for t in (l.split() for l in open(p)) if len(t) == 4]
A, B = rd(sys.argv[1]), rd(sys.argv[2]); a, b = [[x for x in L if x[1] == 'snd'] for L in (A, B)]; end = max(x[0] for x in B)
nm = lambda k: 'AY' if k in ('c802', 'c803') else 'MSM5232' if k[:2] == 'c9' else 'DAC' if k == 'd600' else 'volume ' + k
print(f'{end / 8e6:.1f} s; writes core {len(a)}, MAME {len(b)}'); ca, cb = Counter(nm(x[2]) for x in a), Counter(nm(x[2]) for x in b); print('  by chip, core/MAME:', ', '.join(f'{k} {ca[k]}/{cb[k]}' for k in sorted(cb | ca)))
n = min(len(a), len(b)); s = next((i for i in range(n) if a[i][2:] != b[i][2:]), n); eq = sum(a[i][2:] == b[i][2:] for i in range(n)); dt = [(a[i][0] - b[i][0]) / 8 for i in range(s)]
print(f'  in order: first {s} of {max(len(a), len(b))} equal' + (f'; first difference at {b[s][0] / 8e6:.3f} s: core {a[s][2:]}, MAME {b[s][2:]}' if s < n else '; no difference' if len(a) == len(b) else '; one list goes on') + f'; time difference of these {min(dt):.2f} to {max(dt):.2f} us')
if F0: u, w = [[x for x in L if x[0] >= F0 * P] for L in (a, b)]; print(f'  from picture {F0} on ({(end - F0 * P) / 8e6:.1f} s): {len(u)} / {len(w)}, equal {sum(x[2:] == y[2:] for x, y in zip(u, w))}')
for k in sorted(cb):
    x, y = [[z[2:] for z in L if nm(z[2]) == k] for L in (a, b)]; m = min(len(x), len(y)); print(f'  {k} alone, order: first', next((i for i in range(m) if x[i] != y[i]), m), 'of', len(x), '/', len(y))
def gaps(L, name):
    t = [x[0] for x in L if x[2] != 'd600']; g = sorted(((t[i + 1] - t[i], t[i]) for i in range(len(t) - 1)), reverse=True)[:5]; print(f'  {name}: last write {t[-1] / 8e6:.2f} s; longest times without a write', ', '.join(f'{d / 8e6:.2f} s at {x / 8e6:.1f}' for d, x in g))
gaps(a, 'core'); gaps(b, 'MAME')
c, d = [[x for x in L if x[1] == 'reg' and x[2] == 'd400'] for L in (A, B)]; print('  commands of the main program', len(c), '/', len(d), 'equal', sum(x[3] == y[3] for x, y in zip(c, d)))
sec = lambda L: Counter(x[0] // 8000000 for x in L); p, q = sec(a), sec(b); bad = [i for i in range(int(end / 8e6)) if (p[i] == 0) != (q[i] == 0)]; print('  seconds in which only one of the two writes:', bad)
