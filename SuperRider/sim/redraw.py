#!/usr/bin/env python3
"""redraw.py <mame folder> <simulation prefix> <tb> <rom image>: MAME draws a picture
at one moment, the board line by line, so pictures differ while the program changes
the screen. This lets the core draw the ones that differ again from the memory MAME
saved with them: if the picture is then equal, only the moment was different.
Colour sets 2 and 3 of the sprites are taken as 0 and 1, as MAME does. Only the
random sprites of the memory test at the start use them."""
import glob, os, re, subprocess, sys, tempfile
import numpy as np
cap, sim, tb, rom = sys.argv[1:5]
ok = n = 0; left = []
with tempfile.TemporaryDirectory() as tmp:
    for f in sorted(glob.glob(cap + '/f*.pix')):
        k = int(re.search(r'f(\d+)\.pix', f)[1]); g = f'{sim}_{k:05d}.rgb'
        if not os.path.exists(g): continue
        a = np.fromfile(f, np.uint8).reshape(-1, 4)[:, 2::-1]; b = np.fromfile(g, np.uint8).reshape(-1, 3)
        if a.shape == b.shape and (a == b).all(): continue
        m = np.fromfile(f[:-3] + 'ram', np.uint8); m[0x1442:0x1500:4] &= 0xFD; m.tofile(tmp + '/m')
        n += 1; subprocess.run([tb, rom, '2', tmp + '/s', 'state=' + tmp + '/m', 'first=2'], check=True, stdout=subprocess.DEVNULL)
        d = int((a != np.fromfile(tmp + '/s_00002.rgb', np.uint8).reshape(-1, 3)).any(1).sum()); ok += d == 0
        if d: left.append((k, d))
print(f'{ok} of {n} differing pictures equal when drawn from the memory of MAME')
if left: print('  not explained (number, dots):', left)
