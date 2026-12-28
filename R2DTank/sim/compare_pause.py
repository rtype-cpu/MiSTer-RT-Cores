#!/usr/bin/env python3
"""compare_pause.py <prefix of the run without pauses> <prefix with pauses> ...: the memory of every saved picture."""
import glob, sys
import numpy as np
for p in sys.argv[2:]:
    n = e = 0; bad = []
    for f in sorted(glob.glob(sys.argv[1] + '_*.ram')):
        x, y = np.fromfile(f, np.uint8), np.fromfile(p + f[len(sys.argv[1]):], np.uint8); d = np.flatnonzero(x != y)
        n += 1; e += len(d) == 0
        if len(d): bad.append((f[-9:-4], len(d), hex(d[0])))
    print(f'{p}: {e} of {n} memory dumps equal', bad[:8])
