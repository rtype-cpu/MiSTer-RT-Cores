#!/usr/bin/env python3
"""test_video.py <capture folder> [jobs]: the picture circuit fed with MAME's memory,
against MAME's picture of the same frame, with Flip Screen off and on."""
import glob, os, subprocess, sys, tempfile
from concurrent.futures import ThreadPoolExecutor
import lib
here = lib.here; cap = sys.argv[1]; T = lib.table(cap)
def one(f):
    want = lib.mame(f.replace('_ram', '_pix'), T)
    with tempfile.TemporaryDirectory() as d:
        r = []
        for flip in 0, 1:
            subprocess.run([here + '/obj/tb', lib.IMG, '3', d + '/x', 'state=' + f, 'first=2', f'flip={flip}'], check=True, stdout=subprocess.DEVNULL)
            g = lib.ppm(d + '/x_00002.ppm'); r.append(int((g[::-1, ::-1] if flip else g).__ne__(want).any(2).sum()))
        return f, r
with ThreadPoolExecutor(int(sys.argv[2]) if len(sys.argv) > 2 else 4) as p: R = list(p.map(one, sorted(glob.glob(cap + '/f*_ram.bin'))))
for f, r in R:
    if any(r): print(os.path.basename(f), 'dots different:', r)
print(cap, f'{sum(r[0] == 0 for _, r in R)} of {len(R)} pictures equal, flipped {sum(r[1] == 0 for _, r in R)}')
