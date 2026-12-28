#!/usr/bin/env python3
"""check_differ.py <tb> <rom image> <meteors 0/1> <mame folder> <simulation prefix>
Pictures that differ after compare_run.py: draws them again from MAME's memory of that
moment. Equal then means that only the moment of drawing was different."""
import os, subprocess, sys
import numpy as np
tb, rom, met, cap, sim = sys.argv[1:6]
ks = [int(x) for x in open(sim + '_differ.txt').read().split()]
if not ks: print('  no pictures to check'); sys.exit()
with open(sim + '.state', 'wb') as f:
    for k in ks: f.write(open(f'{cap}/f{k:05d}.ram', 'rb').read())
subprocess.run([tb, rom, str(len(ks)), sim + '_again', f'state={sim}.state', f'meteors={met}'], check=True, stdout=subprocess.DEVNULL)
good = 0; bad = []
for i, k in enumerate(ks, 1):
    a = np.fromfile(f'{cap}/f{k:05d}.pix', np.uint8).reshape(-1, 4)
    a = (a[:, 2] > 0) * 4 + (a[:, 1] > 0) * 2 + (a[:, 0] > 0) * 1
    g = f'{sim}_again_{i:05d}.pix'; d = int((a != np.fromfile(g, np.uint8)).sum()); os.remove(g)
    good += d == 0
    if d: bad.append((k, d))
os.remove(sim + '.state')
print(f'  {good} of the {len(ks)} pictures that differ are equal when drawn from the memory of MAME', bad[:10] or '')
