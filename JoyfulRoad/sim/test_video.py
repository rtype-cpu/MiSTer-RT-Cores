#!/usr/bin/env python3
"""test_video.py images captures [every]: MAME's pictures against the model with MAME's
rules, and the core's pictures, made from MAME's memory, against the model with the board's.
Every fourth picture is drawn with Flip Screen on and turned back."""
import glob, os, subprocess, sys, tempfile
from multiprocessing import Pool
import numpy as np
here = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, here)
from model import Model
def job(a):
    f, img, flip = a; m = Model(open(img, 'rb').read()); st = open(f, 'rb').read()
    mame = np.frombuffer(open(f.replace('_ram', '_pix'), 'rb').read(), np.uint8).reshape(240, 320, 4)[:, :, 2::-1]
    a, b = m.draw(st, False), m.draw(st)
    with tempfile.TemporaryDirectory() as t:
        subprocess.run([here + '/obj/tb', img, '3', t + '/p', 'state=' + f, 'first=2', 'flip=%d' % flip], check=True, stdout=subprocess.DEVNULL)
        core = np.frombuffer(open(t + '/p_00002.ppm', 'rb').read()[-240 * 320 * 3:], np.uint8).reshape(240, 320, 3)
    if bool(flip) == bool(st[0x1d04] >> 4 & 1): core = core[::-1, ::-1]      # the board scans the other way round, but not with INV
    d = lambda x, y: int((x != y).any(2).sum())
    return os.path.relpath(f, sys.argv[2]), d(mame, a), d(core, b), st[0x1d04] >> 4 & 1
if __name__ == '__main__':
    fs = sorted(glob.glob(sys.argv[2] + '/*/*/f*_ram.bin'))[::int(sys.argv[3]) if len(sys.argv) > 3 else 1]
    fs = [f for f in fs if os.path.exists(f.replace('_ram', '_pix'))]
    jobs = [(f, os.path.join(sys.argv[1], os.path.relpath(f, sys.argv[2]).split('/')[0] + '.bin'), i % 4 == 3) for i, f in enumerate(fs)]
    with Pool(3) as p: res = p.map(job, jobs, 1)
    for r in res:
        if r[1] or r[2]: print('%s: MAME differs from model in %d dots, core from model in %d' % r[:3])
    print(len(res), 'pictures; MAME as model:', sum(not r[1] for r in res), '; core as model:', sum(not r[2] for r in res), '; turned by the board', sum(r[3] for r in res))
