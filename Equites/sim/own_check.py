#!/usr/bin/env python3
"""Watches a long run of the core as built. usage: own_check.py <pipe> <folder>
Writes own.txt: pictures, different ones, longest stretch without a change, and whether the start-up screen came back."""
import hashlib, sys
N = 256 * 208 * 3; i = same = most = at = 0; last = None; seen = set(); boot = set(); again = []
with open(sys.argv[1], 'rb') as f:
    while len(b := f.read(N)) == N:
        i += 1; h = hashlib.md5(b).digest(); same = same + 1 if h == last else 0; last = h
        if same > most: most, at = same, i
        blank = b == b[:3] * (N // 3)
        if i <= 200 and not blank: boot.add(h)
        elif i > 400 and h in boot: again.append(i)
        seen.add(h)
        if i % 1200 == 0: open(f'{sys.argv[2]}/p{i:05d}.rgb', 'wb').write(b)
open(sys.argv[2] + '/own.txt', 'w').write(f'{i} pictures, {len(seen)} different, longest without a change {most} (to {at}), start-up screen again at {again[:10]}\n')
