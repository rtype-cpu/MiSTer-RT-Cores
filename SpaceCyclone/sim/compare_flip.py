#!/usr/bin/env python3
"""compare_flip.py <normal> <flipped> first last [same]: is each flipped picture a half turn of the normal one?
Dots that differ are looked up in .chg, the dots whose memory changed while the picture was drawn."""
import sys, numpy as np
A, B, a, b = sys.argv[1], sys.argv[2], int(sys.argv[3]), int(sys.argv[4])
same = len(sys.argv) > 5     # the second run is not flipped
L = lambda d, n, e, k: np.fromfile(f'{d}/f_{n:05d}.{e}', np.uint8).reshape(224, 256, k)
eq = ram = chgeq = inside = outside = 0; bad = []; most = 0; kinds = {}; ends = 0; frames = []
for n in range(a, b + 1):
    p, q = L(A, n, 'rgb', 3), L(B, n, 'rgb', 3)
    q = q if same else q[::-1, ::-1]
    x, y = (np.fromfile(f'{d}/f_{n:05d}.ram', np.uint8) for d in (A, B)); d = x != y; d[0x3C0:0x400] = False; ram += not d.any()
    c = L(A, n, 'chg', 1)[..., 0]; chgeq += (c == L(B, n, 'chg', 1)[..., 0]).all()
    d = (p != q).any(2); k = int(d.sum())
    if not k: eq += 1; continue
    frames.append(n); most = max(most, k); u = d & (c == 0); inside += k - int(u.sum()); outside += int(u.sum())
    if u.any(): bad.append((n, int(u.sum())))
    for v in np.unique(c[d]): kinds[int(v)] = kinds.get(int(v), 0) + int((c[d] == v).sum())
print(f'pictures {a}-{b}: {eq} of {b-a+1} {'the same' if same else 'exact half turns'}; {len(frames)} differ, at most {most} dots')
print(f'dots that differ: {inside} where memory changed during the picture, {outside} elsewhere {bad[:10]}')
print(f'by kind (1 bitmap, 2 sprite, 4 stars): {kinds}; memory equal in {ram}, list of changes equal in {chgeq} pictures')
open('differ.txt', 'w').write(' '.join(map(str, frames)))
