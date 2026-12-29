#!/usr/bin/env python3
"""test_flip.py <image.bin> <game> <capture folder> [every n-th]     the turned picture must be an exact half turn"""
import glob, os, subprocess, sys, tempfile
import numpy as np
rom, game, cap = sys.argv[1:4]; n = int(sys.argv[4]) if len(sys.argv) > 4 else 1
tb = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'obj', 'tb'); tmp = tempfile.mkdtemp(); ok = []; plain = 0
def ppm(f): b = open(f, 'rb').read(); return np.frombuffer(b[b.index(b'255\n') + 4:], np.uint8).reshape(224, 256, 3)
for f in sorted(glob.glob(cap + '/f*_ram.bin'))[::n]:
    for t in '01': subprocess.run([tb, rom, game, '3', f'{tmp}/{t}', 'state=' + f, 'first=2', 'flip=' + t], check=True, stdout=subprocess.DEVNULL)
    a, b = ppm(tmp + '/0_00002.ppm'), ppm(tmp + '/1_00002.ppm'); ok.append((a[::-1, ::-1] == b).all()); plain += (a == a[0, 0]).all()
print(f'{cap}: {sum(ok)} of {len(ok)} turned pictures are an exact half turn ({plain} of them one colour)')
