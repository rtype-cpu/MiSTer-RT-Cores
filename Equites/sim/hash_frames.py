#!/usr/bin/env python3
"""Reads BGRA pictures of 256 x 208 from stdin, writes a short hash of each."""
import hashlib, sys
N = 256 * 208 * 4
while len(b := sys.stdin.buffer.read(N)) == N:
    o = bytearray(N // 4 * 3); o[0::3] = b[2::4]; o[1::3] = b[1::4]; o[2::3] = b[0::4]
    print(hashlib.md5(o).hexdigest()[:16])
