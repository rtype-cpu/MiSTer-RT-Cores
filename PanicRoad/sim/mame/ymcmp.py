#!/usr/bin/env python3
"""ymcmp.py core.gz mame.gz [core offset ms] : every write of the sound program to the YM2151, core against MAME, in order and in time.
The waiting loop (0f to register 14 over and over) is left out. Logs: lines of ' ym ', ' frame ', ' cmd ', gzip."""
import sys, gzip, subprocess, collections, tempfile, os
def rd(f):
    r = None; w = []; cm = []; fr = 0; end = 0; po = 0
    for l in gzip.open(f, 'rt'):
        p = l.split()
        if len(p) != 4: continue
        t = int(p[0]); end = t
        if p[1] == 'frame': fr += 1
        if p[1] == 'cmd': cm.append((t, p[2] + p[3]))
        if p[1] == 'ym':
            if p[2] == '0000': r = p[3]
            elif (r, p[3]) == ('14', '0f'): po += 1
            else: w.append((t, r + '=' + p[3]))
    return w, cm, fr, end, po
def lcs(a, b):      # pairs of equal entries, by the program diff
    n = []
    for x in (a, b):
        f = tempfile.NamedTemporaryFile('w', delete=False); f.write('\n'.join(x) + '\n'); f.close(); n.append(f.name)
    o = subprocess.run(['diff', '-d', '--speed-large-files', '--old-line-format=-', '--new-line-format=+', '--unchanged-line-format==', *n], capture_output=True, text=True).stdout
    [os.unlink(x) for x in n]; i = j = 0; r = []
    for c in o:
        if c == '=': r.append((i, j)); i += 1; j += 1
        elif c == '-': i += 1
        else: j += 1
    return r
def show(k, a, b):
    x, y = [v for _, v in a], [v for _, v in b]; m = min(len(x), len(y)); s = next((i for i in range(m) if x[i] != y[i]), m); p = lcs(x, y)
    d = sorted((a[i][0] - b[j][0]) / 8000 for i, j in p); q = lambda f: d[int(f * (len(d) - 1))] if d else 0
    F = f'first difference at write {s}' + (f' ({a[s][0]/8e6:.3f} s core {x[s]}, {b[s][0]/8e6:.3f} s MAME {y[s]})' if s < m else ' (none)')
    print(f'  {k}: core {len(x)}, MAME {len(y)}; same place {sum(u == v for u, v in zip(x, y))}, in order {len(p)}; {F}; core later by ms: min {q(0):.2f} 1% {q(.01):.2f} median {q(.5):.2f} 99% {q(.99):.2f} max {q(1):.2f}')
    return p
(a, ca, fa, ea, pa), (b, cb, fb, eb, pb) = rd(sys.argv[1]), rd(sys.argv[2]); e = min(ea, eb); a = [x for x in a if x[0] <= e]; b = [x for x in b if x[0] <= e]
print(f'== {sys.argv[1]} {sys.argv[2]}: {e/8e6:.1f} s, {fa}/{fb} pictures, waiting writes {pa}/{pb}')
show('commands', ca, cb); p = show('all writes', a, b)
A, B = collections.Counter(v for _, v in a), collections.Counter(v for _, v in b); print('  same writes, order free:', sum((A & B).values()), 'of', max(len(a), len(b)), '; only core', list((A - B).items())[:8], '; only MAME', list((B - A).items())[:8])
sel = lambda w, f: [x for x in w if f(x[1])]
show('timer ticks (14)', sel(a, lambda v: v[:2] == '14'), sel(b, lambda v: v[:2] == '14'))
show('without timer', sel(a, lambda v: v[:2] != '14'), sel(b, lambda v: v[:2] != '14'))
tot = eq = 0; bad = []
for c in range(8):      # each channel by itself: key on/off, notes, volumes
    f = lambda v: (v[:2] == '08' and int(v[3:], 16) & 7 == c) or (int(v[:2], 16) >= 0x20 and int(v[:2], 16) & 7 == c)
    x, y = sel(a, f), sel(b, f); q = lcs([v for _, v in x], [v for _, v in y]); tot += max(len(x), len(y)); eq += len(q)
    if len(q) < max(len(x), len(y)): s = next((i for i, (u, v) in enumerate(zip(x, y)) if u[1] != v[1]), min(len(x), len(y))); bad.append((c, len(x), len(y), len(q), x[s] if s < len(x) else 'end', y[s] if s < len(y) else 'end'))
print(f'  channel by channel: {eq} of {tot} equal in order', bad)
def gap(w): w = [t for t, v in w if v[:2] == '08' and int(v[3:], 16) & 0x78]; return max(((v - u) / 8e6, u / 8e6) for u, v in zip(w, w[1:] + [e])) if w else 0
print('  longest time without a new note, and from when: core %.3f s at %.2f, MAME %.3f s at %.2f' % (*gap(a), *gap(b)))
