#!/usr/bin/env python3
"""compare_pix.py <MAME capture folder> <simulation folder>    dot for dot
The simulation's pictures are f00060.ppm (whole runs) or f00060/f00000.ppm (test_video.sh)."""
import collections, glob, os, sys
import numpy as np
cap, sim = sys.argv[1:3]
same = total = 0; diff = []
for f in sorted(glob.glob(cap + '/f*_pix.bin')):
    n = os.path.basename(f)[:6]
    s = next((p for p in (f'{sim}/{n}.ppm', f'{sim}/{n}/f00000.ppm') if os.path.exists(p)), None)
    if not s: continue
    a = np.fromfile(f, np.uint8).reshape(224, 256, 4)[:, :, 2::-1]
    b = np.frombuffer(open(s, 'rb').read()[-224 * 256 * 3:], np.uint8).reshape(224, 256, 3)
    d = (a != b).any(2); total += 1
    if not d.any(): same += 1; continue
    y, x = np.nonzero(d)
    c = collections.Counter((bytes(a[i, j]).hex(), bytes(b[i, j]).hex()) for i, j in zip(y, x)).most_common(3)
    diff.append(f'  {n}: {d.sum()} dots, x {x.min()}-{x.max()}, line {y.min() + 16}-{y.max() + 16}, MAME/sim ' + ' '.join(f'{p}/{q}x{k}' for (p, q), k in c))
print(f'{total} pictures compared, {same} equal, {total - same} different')
print('\n'.join(diff[:int(os.environ.get("SHOW", "12"))]))
