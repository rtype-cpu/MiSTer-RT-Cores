#!/usr/bin/env python3
"""Compares every hardware write of the core with MAME's.   usage: compare_writes.py <folder>
Per address: do both write the same values in the same order. Also the order over all addresses, and the work RAM at the end.
Writes one line for the main program, one for the sound program, and the addresses that differ."""
import sys, difflib, os
from collections import defaultdict
d = sys.argv[1]
def load(f, snd, core):
    out = []
    for l in open(f):
        p = l.split()
        if snd: out.append((float(p[0]) * 60 if core else int(p[0]), p[1] + p[2], p[3]))
        else: out.append((int(p[0]), p[1] + '/' + p[2], p[3]))
    return out
def same(a, b):
    """equal values in order, when one list may lack or add some"""
    n = 0; m = min(len(a), len(b))
    while n < m and a[n] == b[n]: n += 1
    first = n; i = j = n
    while i < len(a) and j < len(b):          # blocks, so that long lists stay quick
        x, y = a[i:i + 400], b[j:j + 400]; k = 0
        while k < min(len(x), len(y)) and x[k] == y[k]: k += 1
        if k: n += k; i += k; j += k; continue
        mb = [q for q in difflib.SequenceMatcher(None, x, y, False).get_matching_blocks() if q.size]
        if not mb: i += len(x); j += len(y); continue
        n += mb[0].size; i += mb[0].a + mb[0].size; j += mb[0].b + mb[0].size
    return n, first
def go(name, a, b):
    last = min(a[-1][0], b[-1][0])
    A, B = defaultdict(list), defaultdict(list)
    for f, k, v in a: A[k].append((f, v))
    for f, k, v in b: B[k].append((f, v))
    eq = tail = 0; bad = []
    for k in sorted(set(A) | set(B)):
        x, y = [v for _, v in A[k]], [v for _, v in B[k]]; n, first = same(x, y); eq += n
        if n < max(len(x), len(y)):
            f = min([q[first][0] for q in (A[k], B[k]) if first < len(q)] or [0])
            if first == min(len(x), len(y)) and f > last - 5: tail += abs(len(x) - len(y)); continue   # one of the two runs ends a little sooner
            bad.append(f'  {name} {k}: core {len(x)} mame {len(y)} equal {n} first difference at picture {f:.0f}')
    o, first = same([(k, v) for _, k, v in a], [(k, v) for _, k, v in b])
    print(f'{name}: core {len(a)} mame {len(b)} equal per address {eq} (cut off at the end {tail}), addresses that differ {len(bad)} of {len(set(A)|set(B))}; in the order of all addresses {o}, the first {first} without a break')
    print('\n'.join(bad[:40]))
go('main', load(d + '/wr.txt', 0, 1), load(d + '/mame_wr.txt', 0, 0))
if os.path.getsize(d + '/snd.txt'): go('sound', load(d + '/snd.txt', 1, 1), load(d + '/mame_snd.txt', 1, 0))
r, s = open(d + '/ram.bin', 'rb').read(), open(d + '/mame_ram.bin', 'rb').read()
print('work RAM: different bytes', [f'{i:03X}:{x:02X}/{y:02X}' for i, (x, y) in enumerate(zip(r, s)) if x != y][:60])
