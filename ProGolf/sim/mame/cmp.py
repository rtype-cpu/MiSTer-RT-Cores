#!/usr/bin/env python3
"""prep MAME_PREFIX: files for the replay in tb (.vbl, .nmi) from the bus log of MAME
   cmp MAME_PREFIX CORE_PREFIX CORE_TRACE: bus, writes, pictures of both"""
import glob, re, sys
import numpy as np
def load(p):
    a = np.fromfile(p, '<u4'); s = np.where((a & 0x100ffff) == 0xfffc)[0][0]
    return a[s:]
m = sys.argv[2]
A = load(m + '.trace')
if sys.argv[1] == 'prep':
    rd = (A >> 24) == 0
    v = A[rd & ((A & 0xffff) == 0x9600)] >> 16 & 0xff; v.astype(np.uint8).tofile(m + '.vbl')
    ad = A & 0xffff
    coin = np.where(rd & (ad == 0x9000))[0]
    with open(m + '.nmi', 'w') as f:                             # cycle and coin lines, active high as in the core
        for i in np.where(rd & (ad == 0xfffa))[0]:
            if rd[i - 3:i].any(): continue                       # not after three pushes: the ROM test
            k = coin[coin > i][:1]; f.write(f'{i - 7} {int(A[k[0]] >> 22) & 3 if len(k) else 2}\n')
    sys.exit()
c = sys.argv[3]; B = load(sys.argv[4]); n = min(len(A), len(B)); a, b = A[:n], B[:n]
same = a == b      # address, data and direction
bad = np.where(~same)[0]
run = bad[:-4][bad[4:] - bad[:-4] == 4] if len(bad) > 4 else []
end = run[0] if len(run) else n
print(f'bus: {end} of {n} cycles the same, {int((bad < end).sum())} harmless dummy addresses' + (f'; DIFFERENT from {end} on' if len(run) else ''))
if len(run):
    for i in range(end - 6, end + 6): print('  %x %x' % (a[i], b[i]))
def wr(p, k): return [l.split() for l in open(p + '.wr') if l.split()[1] == k]
for k, t in (('m', 'main CPU'), ('s', 'sound CPU')):
    x, y = [[r[2:4] for r in wr(p, k)] for p in (m, c)]; n = min(len(x), len(y)); i = 0
    while i < n and x[i] == y[i]: i += 1
    print(f'{t} writes: {i} of {len(x)} / {len(y)} the same' + ('' if i == n else f', first difference {x[i-1:i+2]} {y[i-1:i+2]}'))
# MAME puts the picture one character further, so its lowest 8 columns are not in the bitmap. Compared: the 248 both show.
raw = lambda f: np.fromfile(f, np.uint8)[:262144].reshape(256, 256, 4)[:, 8:, 2::-1]
ppm = lambda f: np.frombuffer(open(f, 'rb').read()[-196608:], np.uint8).reshape(256, 256, 3)[:, :248]
tot = ex = nb = worst = 0; odd = []
for f in sorted(glob.glob(c + '_*.ppm')):
    k = int(re.search(r'_(\d+)\.ppm', f)[1])
    try: M = {d: raw(f'{m}_{k + d:05d}.raw') for d in (-1, 0, 1)}
    except FileNotFoundError:
        try: M = {0: raw(f'{m}_{k:05d}.raw')}
        except FileNotFoundError: continue
    s = ppm(f); e = {d: (s == M[d]).all(2) for d in M}; o = int((~np.any(list(e.values()), 0)).sum()); d0 = int((~e[0]).sum())
    tot += 1; ex += d0 == 0; nb += o == 0; worst = max(worst, o)
    if d0: odd.append((k, d0, o))
print(f'pictures: {ex} of {tot} equal, {nb} counting the picture before and after; most other dots {worst}', odd[:12])
