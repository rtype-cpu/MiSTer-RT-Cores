#!/usr/bin/env python3
"""same.py <prefix> <prefix> : two runs of the core: memory after every frame and the bytes for the sound chip"""
import sys, numpy as np
A, B = sys.argv[1:3]; L = lambda p: np.memmap(p + '.ram', np.uint8, 'r').reshape(-1, 0x1800)
a, b = L(A), L(B); n = min(len(a), len(b)); d = (a[:n] != b[:n]); full = int(d.any(1).sum()); d[:, 0x700:0x800] = False; f = np.nonzero(d.any(1))[0]
print(f'memory: {n} frames, {n - len(f)} equal ({n - full} with the stack), first difference {f[:1]}, {int(d.sum())} bytes in all')
w = lambda p: [l.split()[3] for l in open(p + '.log') if ' psg ' in l]; x, y = w(A), w(B)
print(f'sound writes: {len(x)}/{len(y)}, equal and in order: {next((i for i, (p, q) in enumerate(zip(x, y)) if p != q), min(len(x), len(y)))}')
