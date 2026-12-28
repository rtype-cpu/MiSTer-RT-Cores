#!/usr/bin/env python3
"""compare_states.py <mame folder> <folder of pictures from tb states=>: the picture circuit fed
with MAME's memory (.ram) against MAME's picture of the same moment (.pix)."""
import glob, os, sys
import numpy as np
cap, sim = sys.argv[1:3]; n = same = 0; bad = []
for f in sorted(glob.glob(cap + '/f*.pix')):
    g = os.path.join(sim, os.path.basename(f)[:-3] + 'rgb')
    if not os.path.exists(g): continue
    a = np.fromfile(f, np.uint8).reshape(-1, 4)[:, 2::-1]; b = np.fromfile(g, np.uint8).reshape(-1, 3)
    d = int((a != b).any(1).sum()); n += 1; same += d == 0
    if d: bad.append((os.path.basename(f)[1:6], d))
print(f'{same} of {n} pictures equal'); print('  that differ (number, dots):', bad[:12]) if bad else None
