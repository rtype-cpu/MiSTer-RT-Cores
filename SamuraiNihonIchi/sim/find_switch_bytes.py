#!/usr/bin/env python3
"""find_switch_bytes.py <output folder of run_all.sh> <set> [frame ...]

Which bytes of the work memory follow a switch setting? Uses the runs dips0 to dips7: a byte
counts for a group of switch bits if it has one value per setting and different values for
different settings, in MAME and in the core alike."""
import collections, glob, os, re, sys
out, s = sys.argv[1:3]; frames = [int(x) for x in sys.argv[3:]] or [600, 720, 840]
sim = os.path.dirname(os.path.abspath(__file__)); D = {}
for i in range(8):
    for l in open(f'{sim}/scripts/dips{i}.txt'):
        t = l.split()
        if t[0] == '0' and t[1][:3] == 'dsw': D[i, t[1]] = int(t[2], 0)
G = [('dsw1', 7), ('dsw1', 0x38), ('dsw1', 0x80), ('dsw2', 3), ('dsw2', 0x0c), ('dsw2', 0x30), ('dsw2', 0x40), ('dsw2', 0x80)]
def core(i, k):
    f = [f'{out}/core/{s}_dips{i}_{j:05d}.ram' for j in (k, k + 1, k - 1)]; return [open(x, 'rb').read() for x in f if os.path.exists(x)]
for k in frames:
    M = [open(f'{out}/mame/{s}/dips{i}/f{k:05d}_ram.bin', 'rb').read()[:0x1000] for i in range(8)]; C = [core(i, k) for i in range(8)]
    for d, m in G:
        v = [D[i, d] & m for i in range(8)]; hit = []
        for a in range(0x1000):
            x = [M[i][a] for i in range(8)]
            if len(set(zip(v, x))) == len(set(v)) == len(set(x)):
                hit.append('%03X %s%s' % (a, dict(sorted(('%02x' % p, '%02x' % q) for p, q in zip(v, x))), '' if all(any(c[a] == x[i] for c in C[i]) for i in range(8)) else ' CORE DIFFERS'))
        print(s, k, d, '%02x' % m, len(hit), hit[:4])
