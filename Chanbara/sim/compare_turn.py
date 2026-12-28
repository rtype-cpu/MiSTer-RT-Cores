#!/usr/bin/env python3
"""compare_turn.py <run> <the same run with turn=1> [rom.bin work_folder]: is the picture an exact half turn?
Pictures that are not are drawn again from the memory they end with, with nothing being written."""
import glob, os, subprocess, sys
from lib import *
a, b = sys.argv[1:3]; ns = sorted(int(f[-9:-4]) for f in glob.glob(b + '_*.ppm')); ns = [n for n in ns if n and os.path.exists(f'{a}_{n:05d}.ppm')][:-1]
bad = []; mem = 0
for n in ns:
    d = int((ppm(f'{a}_{n:05d}.ppm') != ppm(f'{b}_{n:05d}.ppm')[::-1, ::-1]).any(2).sum())
    if d: bad.append((n, d))
    mem += open(f'{a}_{n:05d}.ram', 'rb').read() != open(f'{b}_{n:05d}.ram', 'rb').read()
print(f'{len(ns)} pictures, {ns[0]} to {ns[-1]}: {len(ns) - len(bad)} exact half turns; memory different in {mem}')
print('not exact:', ' '.join(f'{n}:{d}' for n, d in bad))
if len(sys.argv) > 4 and bad:
    w = sys.argv[4]; os.makedirs(w, exist_ok=True); tb = os.path.dirname(os.path.abspath(__file__)) + '/obj/tb'
    open(w + '/s', 'wb').write(b''.join(open(f'{a}_{n:05d}.ram', 'rb').read() for n, _ in bad))
    for t in '01': subprocess.run([tb, sys.argv[3], '1', f'{w}/t{t}', f'states={w}/s', 'turn=' + t], stdout=subprocess.DEVNULL)
    ok = sum(not (ppm(f'{w}/t0_{k + 1:05d}.ppm') != ppm(f'{w}/t1_{k + 1:05d}.ppm')[::-1, ::-1]).any() for k in range(len(bad)))
    print(f'drawn from still memory: {ok} of {len(bad)} exact half turns')
