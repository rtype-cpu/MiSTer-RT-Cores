#!/usr/bin/env python3
"""dips.py outdir [mame_prefix tb_prefix] : what each DIP value and coin run did in the work RAM, MAME and core"""
import sys, os
d = sys.argv[1]; m, t = (sys.argv[2:4] + ['md', 't'])[:2] if len(sys.argv) > 2 else ('md', 't'); L = 0x800
def ram(n, p):
    f = f'{d}/{n}/{p}.ram'; return open(f, 'rb').read() if os.path.exists(f) else b''
def end(n, p, a, f=None):
    r = ram(n, p); k = min(len(ram(n, m)), len(ram(n, t))) // L; k = k - 1 if f is None else f; return r[k*L + a - 0x4000] if len(r) > k*L else -1
def steps(n, p, a):
    r = ram(n, p); k = len(r) // L; v = [r[i*L + a - 0x4000] for i in range(k)]; return [(i, v[i]) for i in range(1, k) if v[i] != v[i-1] and i > 5]
for s in 'ab':
    for i in '0123456789abcdef':
        n = f'c{s}_{i}'
        if ram(n, t): print(n, 'credits after 10 coins, MAME', end(n, m, 0x4316), 'core', end(n, t, 0x4316), '| after the first coin that counted', (steps(n, t, 0x4316) + [(0, 0)])[0], '| steps equal', steps(n, m, 0x4316) == steps(n, t, 0x4316))
if ram('coins', t):
    for p in (m, t): print('coins', p, 'credits (picture, value)', steps('coins', p, 0x4316))
base = ram('short', t)
for n in ('unk', 'nocol', 'chute1', 'noyear', 'live4', 'live5', 'live6'):
    r = ram(n, t); k = min(len(r), len(base)) // L
    f = next((i for i in range(k) if r[i*L+0x400:i*L+L] != base[i*L+0x400:i*L+L]), None); w = next((i for i in range(k) if r[i*L:i*L+0x3a0] != base[i*L:i*L+0x3a0]), None)
    print(n, 'first picture with other characters than the default:', f, 'other work RAM:', w, '| lives at the start, MAME', max((r2[i*L+0x103] for r2 in [ram(n, m)] for i in range(200, len(r2)//L)), default=-1), 'core', max((r[i*L+0x103] for i in range(200, len(r)//L)), default=-1))
