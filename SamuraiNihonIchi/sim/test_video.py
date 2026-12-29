#!/usr/bin/env python3
"""test_video.py <image.bin> <game> <capture folder> [jobs]

The picture circuit alone: shows the memory of each MAME capture with the processors
stopped and compares the picture with MAME's, dot for dot."""
import glob, os, subprocess, sys, tempfile
from concurrent.futures import ThreadPoolExecutor
import numpy as np
rom, game, cap = sys.argv[1:4]; jobs = int(sys.argv[4]) if len(sys.argv) > 4 else os.cpu_count()
tb = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'obj', 'tb'); tmp = tempfile.mkdtemp()
def ppm(f): b = open(f, 'rb').read(); return np.frombuffer(b[b.index(b'255\n') + 4:], np.uint8).reshape(224, 256, 3)
def one(f):
    p = os.path.join(tmp, os.path.basename(f)[:6]); subprocess.run([tb, rom, game, '3', p, 'state=' + f, 'first=2'], check=True, stdout=subprocess.DEVNULL)
    m = np.frombuffer(open(f.replace('_ram', '_pix'), 'rb').read(), np.uint8).reshape(224, 256, 4)[:, :, 2::-1]
    return os.path.basename(f)[1:6], int((ppm(p + '_00002.ppm') != m).any(2).sum())
files = [f for f in sorted(glob.glob(cap + '/f*_ram.bin')) if os.path.exists(f.replace('_ram', '_pix'))]
r = list(ThreadPoolExecutor(jobs).map(one, files)); bad = [x for x in r if x[1]]
print(f'{cap}: {len(r) - len(bad)} of {len(r)} pictures equal', ' '.join(f'{int(a)}({b})' for a, b in bad))
