#!/usr/bin/env python3
"""test_video.py <capture folder> [jobs]: the picture circuit fed with MAME's memory,
against MAME's picture of the same frame, with Flip Screen off and on."""
import glob, os, subprocess, sys, tempfile
from concurrent.futures import ThreadPoolExecutor
import numpy as np
here = os.path.dirname(os.path.abspath(__file__)); cap = sys.argv[1]; sp = 'fspider' in cap
rom = os.environ.get('IMG', os.path.join(here, 'roms')) + ('/fspiderb.bin' if sp else '/jollyjgr.bin')
def ppm(f): return np.frombuffer(open(f, 'rb').read()[-256 * 224 * 3:], np.uint8).reshape(224, 256, 3)
# MAME up to 0.27x mixed blue from 4F and A8, newer versions and the core from 52 and AD
blue = np.arange(256, dtype=np.uint8); blue[[0x4f, 0xa8, 0xf7]] = 0x52, 0xad, 0xff
def pix(f):
    a = np.frombuffer(open(f, 'rb').read(), np.uint8).reshape(224, 256, 4)[:, :, 2::-1].copy(); a[:, :, 2] = blue[a[:, :, 2]]; return a
def one(f):
    want = pix(f.replace('_ram', '_pix'))
    with tempfile.TemporaryDirectory() as d:
        r = []
        for flip in 0, 1:
            subprocess.run([here + '/obj/tb', rom, str(int(sp)), '3', d + '/x', 'state=' + f, 'first=2', f'flip={flip}'], check=True, stdout=subprocess.DEVNULL)
            g = ppm(d + '/x_00002.ppm'); r.append(int((g[::-1, ::-1] if flip else g).__ne__(want).any(2).sum()))
        return f, r
with ThreadPoolExecutor(int(sys.argv[2]) if len(sys.argv) > 2 else 4) as p: R = list(p.map(one, sorted(glob.glob(cap + '/f*_ram.bin'))))
for f, r in R:
    if any(r): print(os.path.basename(f), 'dots different:', r)
print(cap, f'{sum(r[0] == 0 for _, r in R)} of {len(R)} pictures equal, flipped {sum(r[1] == 0 for _, r in R)}')
