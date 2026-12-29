#!/usr/bin/env python3
"""compare_run.py <mame folder> <simulation folder>: compares the saved numbers of one run.
drawn   the picture made from the video RAM at the end of the frame, as MAME draws it
screen  the picture on the monitor (the beam and the processors work at the same time)"""
import sys
import numpy as np
M, S = sys.argv[1:3]
def recs(f, n):
    a = np.fromfile(f, np.uint8); a = a[:len(a) // n * n].reshape(-1, n)
    return {int.from_bytes(x[:4].tobytes(), 'little'): x[4:] for x in a}
def rep(k, bad, n):
    print(f'  {k}: {n - len(bad)} of {n} equal' + (f', differ (frame, count): {bad[:5]} most {max(b[1] for b in bad)}' if bad else ''))
a, b = recs(M + '/run.ram', 4 + 0x8402), recs(S + '/run.ram', 4 + 0x8402)
F = sorted(set(a) & set(b))
for k, x, y in (('shared RAM', 0, 0x400), ('bitmap 1', 0x400, 0x4400), ('bitmap 2', 0x4400, 0x8400), ('output latches', 0x8400, 0x8402)):
    bad = []
    for n in F:
        p, q = a[n][x:y].copy(), b[n][x:y].copy()
        if x == 0x8400: p &= 63; q &= 63
        d = int((p != q).sum())
        if d: bad.append((n, d))
    rep(k, bad, len(F))
a, b = recs(M + '/run.pix', 4 + 256 * 240 * 4), recs(S + '/run.pix', 4 + 256 * 240 * 4)
F = sorted(set(a) & set(b)); bad = []
for n in F:
    p = a[n].reshape(240, 256, 4)[:, :, :3]; q = b[n].reshape(240, 256, 4)[::-1, ::-1, :3]     # MAME turns the picture by 180 degrees
    d = int((p != q).any(2).sum())
    if d: bad.append((n, d))
if F: rep('screen', bad, len(F))
def writes(f):
    r = {}
    for l in open(f):
        t = l.split()
        if not l.endswith('\n'): continue
        r.setdefault({'a': 'sound chip', 'd': 'sound chip', 'v': 'speech', 'p': 'port 5800'}.get(t[1], 'port 4800' if t[1] == '0' else 'port 5000'), []).append((float(t[0]), t[1] + t[2]))
    return r
A, B = writes(M + '/writes.log'), writes(S + '/writes.log')
for r in sorted(set(A) | set(B)):
    a, b = A.get(r, []), B.get(r, []); m = min(len(a), len(b)); s = next((i for i in range(m) if a[i][1] != b[i][1]), m)
    dt = [abs(a[i][0] - b[i][0]) for i in range(s)]
    print(f'  {r}: first {s} of {len(a)}/{len(b)} writes equal, at most {max(dt, default=0)*1000:.3f} ms apart' + (f', then at {a[s][0]:.3f} s' if s < m else ''))
