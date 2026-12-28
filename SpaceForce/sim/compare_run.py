#!/usr/bin/env python3
"""compare_run.py <mame folder> <simulation prefix>
Pictures, memory and every write to sound chips, sound code, latch and lamps of a run.
latch7 is left out: the program toggles it all the time while it waits."""
import glob, os, re, sys
import numpy as np
cap, sim = sys.argv[1:3]

def rgb(f):                                   # MAME: 4 bytes per dot, blue first
    a = np.fromfile(f, np.uint8).reshape(-1, 4)
    assert set(np.unique(a[:, :3])) <= {0, 255}
    return (a[:, 2] > 0) * 4 + (a[:, 1] > 0) * 2 + (a[:, 0] > 0) * 1    # as the core: red, green, blue

n = same = ns = nr = blank = 0; bad = []; mem = {}; differ = []
for f in sorted(glob.glob(cap + '/f*.pix')):
    k = int(re.search(r'f(\d+)\.pix', f)[1]); g = f'{sim}_{k:05d}.pix'
    if not os.path.exists(g): continue
    a, b = rgb(f), np.fromfile(g, np.uint8); d = int((a != b).sum()); n += 1; same += d == 0; blank += not a.any()
    if d: bad.append((k, d)); differ.append(k)
    r, q = f[:-3] + 'ram', g[:-3] + 'ram'
    if os.path.exists(r) and os.path.exists(q):
        x, y = np.fromfile(r, np.uint8), np.fromfile(q, np.uint8); x[4096] &= 0x7F; y[4096] &= 0x7F
        e = np.flatnonzero(x != y); nr += 1; ns += len(e) == 0
        for i in e: mem.setdefault(int(i), []).append(k)
print(f'{same} of {n} pictures equal ({blank} of them black), {ns} of {nr} memory dumps equal')
if bad: print('  pictures that differ (number, dots):', bad[:15], '...' if len(bad) > 15 else '')
if mem:
    w = lambda i: ('4000 8000 9000 A000 latch'.split()[i >> 10]) + '+%03X' % (i & 1023)
    print('  memory that differs (place, times):', [(w(i), len(v)) for i, v in sorted(mem.items(), key=lambda t: -len(t[1]))[:12]], len(mem), 'places')
open(sim + '_differ.txt', 'w').write('\n'.join(map(str, differ)))

def writes(*files):
    r = {}
    for f in files:
        for l in open(f):
            t = l.split()
            if len(t) == 3 and t[1] != 'latch7': r.setdefault(re.sub('[0-9]$', '', t[1]), []).append((float(t[0]), t[1] + ' ' + t[2]))
    return r

def by_chip(cap, sim):
    """The program may serve the chips in another order when a sound code comes some microseconds
    earlier. So each chip alone: the longest run of equal bytes from the start, and the bytes
    that are left over when both lists are lined up."""
    import difflib
    x, y = ([[], [], []] for _ in range(2))
    for f, r in ((cap + '/sn.log', x), (sim + '.log', y)):
        for l in open(f):
            t = l.split()
            if len(t) == 3 and t[1][:2] == 'sn': r[int(t[1][2])].append(t[2])
    for c in range(3):
        a, b = x[c], y[c]; extra = i = j = 0
        while i < len(a) and j < len(b):                     # in pieces, difflib is slow on long lists
            if a[i:i + 400] == b[j:j + 400]: i += 400; j += 400; continue
            m = difflib.SequenceMatcher(None, a[i:i + 800], b[j:j + 800], False)
            q = [z for z in m.get_matching_blocks() if z.size >= 1 and z.a < 400]
            if not q: extra += 800; i += 400; j += 400; continue
            n = sum(z.size for z in q); extra += q[-1].a + q[-1].size - n + q[-1].b + q[-1].size - n
            i += q[-1].a + q[-1].size; j += q[-1].b + q[-1].size
        print(f'  sn{c} alone: MAME {len(a)}, core {len(b)}; {extra} bytes without a partner')

A, B = writes(cap + '/writes.log', cap + '/sn.log'), writes(sim + '.log')
ok = True
for r in sorted(set(A) | set(B)):
    a, b = A.get(r, []), B.get(r, [])
    end = min(a[-1][0] if a else 0, b[-1][0] if b else 0)
    m = min(len(a), len(b)); s = next((i for i in range(m) if a[i][1] != b[i][1]), m)
    dt = max((abs(a[i][0] - b[i][0]) for i in range(s)), default=0)
    print(f'  {r}: MAME {len(a)}, core {len(b)}; first {s} equal, at most {dt*1000:.2f} ms apart' + ('' if s >= m else f'  FIRST DIFFERENCE at {a[s][0]:.4f} s: MAME {a[s][1]}, core {b[s][0]:.4f} s {b[s][1]}'))
by_chip(cap, sim)
