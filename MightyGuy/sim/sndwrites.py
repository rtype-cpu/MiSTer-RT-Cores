#!/usr/bin/env python3
"""sndwrites.py core.log[.zst] mame.log[.zst] [seconds] : every write of the sound program to
its two chips against MAME, in order and time, up to this second.

A write is "chip register value". GNU diff finds the longest common row. A write that is
in both, but on the other side of its neighbours, is "moved". Every tick of the tempo timer
is answered with writes to 1412M2 registers 40-43; these are counted on their own, because
the number of ticks before an event can differ by one."""
import sys, subprocess, collections, bisect, tempfile, os
MS = 48000.0; END = float(sys.argv[3]) * 48e6 if len(sys.argv) > 3 else 1e18
def load(p):
    f = subprocess.Popen(['zstd', '-dc', p], stdout=subprocess.PIPE, text=True).stdout if p.endswith('.zst') else open(p)
    o, cmd, sel = [], [], ['--', '--']
    for l in f:
        t = l.split()
        if len(t) < 4 or int(t[0]) > END: continue
        if t[1] == 'main' and t[2] == '44': cmd.append((int(t[0]), t[3]))
        if t[1] != 'snd': continue
        a = int(t[2], 16); c = a >> 1
        if a & 1: o.append((int(t[0]), ('FM ' if c == 0 else 'NB ') + sel[c] + ' ' + t[3]))
        else: sel[c] = t[3]
    return o, cmd
(a, ca), (b, cb) = load(sys.argv[1]), load(sys.argv[2])
tick = lambda x: x[1][:5] in ('NB 40', 'NB 41', 'NB 42', 'NB 43')
ct = [x[0] for x in ca]
def report(name, a, b):
    d = tempfile.mkdtemp()
    for n, r in (('a', a), ('b', b)): open(d + '/' + n, 'w').write(''.join(x[1] + '\n' for x in r))
    out = subprocess.run(['diff', '-d', '--speed-large-files', '--old-line-format=-', '--new-line-format=+', '--unchanged-line-format==', d + '/a', d + '/b'], capture_output=True, text=True).stdout
    i = j = 0; eq = []; oa = []; ob = []
    for c in out:
        if c == '=': eq.append((i, j)); i += 1; j += 1
        elif c == '-': oa.append(i); i += 1
        else: ob.append(j); j += 1
    assert i == len(a) and j == len(b)
    left = collections.defaultdict(list)
    for j in ob: left[b[j][1]].append(j)
    moved = []; only = []
    for i in oa:
        l = left[a[i][1]]; k = min(l, key=lambda j: abs(b[j][0] - a[i][0]), default=None)
        if k is not None and abs(b[k][0] - a[i][0]) < 50 * MS: l.remove(k); moved.append((i, k))
        else: only.append(i)
    miss = sorted(j for l in left.values() for j in l)
    q = sorted(abs(a[i][0] - b[j][0]) / MS for i, j in eq); m = sorted(abs(a[i][0] - b[j][0]) / MS for i, j in moved)
    print(f'{name}: core {len(a)}, MAME {len(b)}; equal and in order {len(eq)}, moved {len(moved)}, only in the core {len(only)}, only in MAME {len(miss)}')
    z = sorted([(a[i][0], 'core ' + a[i][1]) for i in oa] + [(b[j][0], 'MAME ' + b[j][1]) for j in ob])
    print('  first difference:', f'{z[0][0] / 48e6:.4f} s {z[0][1]}' if z else 'none')
    if q: print(f'  time of equal writes against MAME: half within {q[len(q) // 2]:.4f} ms, 99% within {q[len(q) * 99 // 100]:.3f}, most {q[-1]:.3f}' + (f'; moved ones: most {m[-1]:.3f} ms' if m else ''))
    e = sorted([(a[i][0], 'core ' + a[i][1]) for i in only] + [(b[j][0], 'MAME ' + b[j][1]) for j in miss])
    if e:
        g = [[e[0]]]
        for x in e[1:]: (g[-1].append(x) if x[0] - g[-1][-1][0] < 100 * MS else g.append([x]))
        print(f'  only in one of them, {len(g)} moments:')
        for w in g[:14]:
            t = w[0][0]; k = bisect.bisect_right(ct, t + 5 * MS); print(f'    {t / 48e6:.4f} s {len(w)} writes', [x[1] for x in w[:5]], 'last commands', [f'{ca[y][1]} {(t - ca[y][0]) / MS:.2f} ms before' for y in range(max(0, k - 3), k)])
report('FM chip', [x for x in a if x[1][0] == 'F'], [x for x in b if x[1][0] == 'F'])
S = ('11', '18', '32', '51', '52'); f = lambda r: [x for x in r if x[1][0] == 'N' and x[1][3:5] in S and x[1][3:] != '32 05']
report('samples and speed (1412M2)', f(a), f(b))
report('decoder and the rest (1412M2)', [x for x in a if x[1][0] == 'N' and not tick(x)], [x for x in b if x[1][0] == 'N' and not tick(x)])
report('all but the tempo ticks', [x for x in a if not tick(x)], [x for x in b if not tick(x)])
T = [[x[0] for x in r if x[1][:5] == 'NB 40'] for r in (a, b)]; print(f'tempo ticks: core {len(T[0])}, MAME {len(T[1])}')
for n, r in (('core', a), ('MAME', b)):              # does the music stop?
    n1 = [x[0] for x in r if x[1][:5] == 'NB 40']; g = sorted(((y - x) / 48e6, x / 48e6) for x, y in zip(n1, n1[1:]))[-3:]
    k = [x[0] for x in r if x[1][:4] == 'FM b' and x[1][:5] != 'FM bd' and int(x[1][6:], 16) & 0x20]; h = sorted(((y - x) / 48e6, x / 48e6) for x, y in zip(k, k[1:]))[-6:]
    print(f'{n}: longest time without a tick', ' '.join(f'{x:.3f} s at {t:.1f}' for x, t in g), '| notes', len(k), 'longest without a note', ' '.join(f'{x:.2f} s at {t:.1f}' for x, t in h), f'| last note {k[-1] / 48e6:.2f} s of {r[-1][0] / 48e6:.2f}')
print('sound commands: core', len(ca), 'MAME', len(cb), 'same row', [x[1] for x in ca] == [x[1] for x in cb], 'most time apart %.4f ms' % max((abs(x[0] - y[0]) / MS for x, y in zip(ca, cb)), default=0))
