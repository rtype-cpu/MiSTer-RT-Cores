#!/usr/bin/env python3
"""Reads the board's pictures (RGB, 256 x 208) from a pipe and writes a short hash of each.
usage: game_hash.py <pipe> <mame.txt> <folder>
Pictures that MAME doesn't show within 12 frames are kept in <folder> for near_frames.py."""
import hashlib, os, sys
N = 256 * 208 * 3
m = open(sys.argv[2]).read().split() if os.path.exists(sys.argv[2]) else []
os.makedirs(sys.argv[3], exist_ok=True)
for f in os.listdir(sys.argv[3]): os.remove(os.path.join(sys.argv[3], f))
i = 0
with open(sys.argv[1], 'rb') as f:
    while len(b := f.read(N)) == N:
        h = hashlib.md5(b).hexdigest()[:16]; print(h, flush=True); i += 1
        if h not in m[max(0, i - 13):i + 12]: open(f'{sys.argv[3]}/{i:05d}.rgb', 'wb').write(b)
