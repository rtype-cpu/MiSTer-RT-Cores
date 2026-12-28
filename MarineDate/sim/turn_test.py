#!/usr/bin/env python3
"""turn_test.py normal_dir turned_dir : the added Flip Screen may only turn the picture, the game must stay the same"""
import os, sys, gzip, numpy as np
a, b = sys.argv[1:3]; L = 0x800; S = 256*224*4
ra, rb = (open(f'{d}/t.ram', 'rb').read() for d in (a, b)); ia, ib = ([int(x) for x in open(f'{d}/t.idx').read().split()] for d in (a, b))
n = min(len(ra)//L, len(rb)//L, len(ia), len(ib)) - 1
def pics(d, idx):
    g = open(f'{d}/t.raw', 'rb') if os.path.isfile(f'{d}/t.raw') else gzip.open(f'{d}/t.raw.gz'); k = -1
    for i in idx:
        while k < i: p = g.read(S); k += 1
        yield np.frombuffer(p, np.uint32).reshape(224, 256) & 0xffffff
same = 0; bad = []
for f, (p, q) in enumerate(zip(pics(a, ia[:n]), pics(b, ib[:n]))):
    if (p == q[::-1, ::-1]).all(): same += 1
    else: bad.append((f, int((p != q[::-1, ::-1]).sum())))
ram = sum(ra[f*L:f*L+0x3a0] == rb[f*L:f*L+0x3a0] and ra[f*L+0x400:f*L+L] == rb[f*L+0x400:f*L+L] for f in range(n))
w = lambda d: [l.split(None, 1)[1] for l in open(f'{d}/t.log') if ' out ' in l]
wa, wb = w(a), w(b); k = min(len(wa), len(wb)); print(f'{n} frames | turned picture same {same} | RAM same {ram} | first {k} port writes equal: {wa[:k] == wb[:k]} | others {bad[:20]}')
