#!/usr/bin/env python3
"""check_flip.py <tb> <rom image> <meteors 0/1> <fuzz.state> <pictures> <work prefix>
Draws the same memories with Flip Screen off and on: the second must be the first turned by
exactly 180 degrees, whatever the program's own flip is."""
import os, subprocess, sys
import numpy as np
tb, rom, met, state, n, out = sys.argv[1:7]; n = int(n)
for f in (0, 1): subprocess.run([tb, rom, str(n), f'{out}_{f}', f'state={state}', f'meteors={met}', f'flip={f}'], check=True, stdout=subprocess.DEVNULL)
good = lit = 0
for i in range(1, n + 1):
    p = [f'{out}_{f}_{i:05d}.pix' for f in (0, 1)]; a, b = (np.fromfile(x, np.uint8) for x in p)
    good += bool((a == b[::-1]).all()); lit += bool(a.any() and (a != b).any())
    for x in p: os.remove(x)
print(f'Flip Screen: {good} of {n} pictures are turned by exactly 180 degrees ({lit} of them change when turned)')
