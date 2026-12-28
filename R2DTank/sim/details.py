#!/usr/bin/env python3
"""details.py <folder with ref/ and out/>: signs that the switches arrived, turns of the
players, pictures turned by half, and totals, from the saved runs."""
import glob, os, re, sys
import numpy as np
R = sys.argv[1]; runs = 'demo play two coin short service'.split() + [f'dip{i}' for i in range(1, 8)] + [f'pos{i:X}' for i in range(16)]
def draw(m, b, flip):
    o = np.arange(0x400, 0x2000); o = 0x1fff - (o - 0x400) if flip else o
    v = m[b * 0x2000 + o]; c = m[0x4000 + b * 0x2000 + o] >> 5
    col = np.repeat(c, 8) * np.unpackbits(v, bitorder='little' if flip else 'big')
    return np.stack([(col >> 2 & 1), (col >> 1 & 1), col & 1], 1).astype(np.uint8) * 255
print('Values in memory at picture 601 (core / MAME): the switch bytes as the game keeps them (0155 A, 0156 B,\n0154 C, bit 1 always 0), lives 010E, bonus 010B, coinage 000E, enemy tanks 000A, extra credit 0171')
cells = (0x155, 0x156, 0x154, 0x10e, 0x10b, 0xe, 0xa, 0x171)
print('run      A     B     C     lives bonus coin  tanks extra   core = MAME')
tot = np.zeros(5, int); turns = []
for n in runs:
    sim = {int(f[-9:-4]): f for f in glob.glob(f'{R}/out/{n}_*.ram')}
    ref = {int(re.search(r'f(\d+)\.ram', f)[1]): f for f in glob.glob(f'{R}/ref/{n}/f*.ram')}
    ks = sorted(set(sim) & set(ref)); k = min(ks, key=lambda k: abs(k - 601))
    a, b = np.fromfile(sim[k], np.uint8), np.fromfile(ref[k], np.uint8)
    print(f'{n:8s}', ' '.join(f'{a[c]:02X}/{b[c]:02X}' for c in cells), '  ', all(a[c] == b[c] for c in cells))
    st = []
    for k in ks:
        g = sim[k][:-3] + 'rgb'
        if not os.path.exists(g): continue
        p = np.fromfile(g, np.uint8).reshape(-1, 3); m = np.fromfile(ref[k], np.uint8); m[0x4000:0x8000] &= 0xe0
        if len(p) != 57344: continue
        d = [int((p != draw(m, m[-1], fl)).any(1).sum()) for fl in (0, 1)]
        tot[0] += 1; fl = d[1] < d[0]; tot[1] += fl; tot[2] += fl and d[1] == 0
        tot[3] += min(d); tot[4] += len(p)
        if fl != (st[-1][1] if st else None): st.append((k, bool(fl)))
        if n not in turns and n in ('two', 'dip4', 'dip7'): turns.append(n); st0 = st; turns.append(st)
print('\nWhen the picture turns by half (picture number, turned), core'); [print(' ', turns[i], turns[i + 1]) for i in range(0, len(turns), 2)]
print(f'\npictures {tot[0]}, turned by half {tot[1]}, of these equal in every dot {tot[2]}; dots that differ in all runs {tot[3]} of {tot[4]}')
