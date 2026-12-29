#!/usr/bin/env python3
"""test_flip.py <image.bin> <capture folder> [every]    Flip Screen must give exactly the same picture, turned by 180 degrees."""
import glob, os, subprocess, sys, tempfile
import numpy as np
rom, cap = sys.argv[1:3]; every = int(sys.argv[3]) if len(sys.argv) > 3 else 1
tb = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'obj', 'tb'); tmp = tempfile.mkdtemp()
def ppm(f): b = open(f, 'rb').read(); return np.frombuffer(b[b.index(b'255\n') + 4:], np.uint8).reshape(224, 256, 3)
files = sorted(glob.glob(cap + '/f*_ram.bin'))[::every]; good = 0
for f in files:
    p = [subprocess.Popen([tb, rom, '3', f'{tmp}/{k}', 'state=' + f, 'first=2', f'flip={k}'], stdout=subprocess.DEVNULL) for k in (0, 1)]
    for q in p: assert q.wait() == 0
    good += (ppm(f'{tmp}/0_00002.ppm') == ppm(f'{tmp}/1_00002.ppm')[::-1, ::-1]).all()
print(f'{cap}: {good} of {len(files)} pictures exactly turned')
