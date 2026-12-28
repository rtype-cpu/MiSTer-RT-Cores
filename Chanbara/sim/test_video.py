#!/usr/bin/env python3
"""test_video.py rom.bin work_folder capture_folder...: the picture circuit fed with MAME's memory
JOBS simulations run at once. TURN=1 turns the picture and expects MAME's turned by 180 degrees."""
import glob, os, subprocess, sys
from lib import *
here = os.path.dirname(os.path.abspath(__file__)); rom, work = sys.argv[1:3]; os.makedirs(work, exist_ok=True)
fs = [f for c in sys.argv[3:] for f in sorted(glob.glob(c + '/*.ram')) if os.path.exists(f[:-3] + 'pix')]
jobs = int(os.environ.get('JOBS', 4)); turn = os.environ.get('TURN', '0'); ps = []; parts = [fs[i::jobs] for i in range(jobs)]
for i, q in enumerate(parts):
    open(f'{work}/s{i}', 'wb').write(b''.join(open(f, 'rb').read() for f in q))
    for f in glob.glob(f'{work}/v{i}_*'): os.remove(f)
    ps.append(subprocess.Popen([here + '/obj/tb', rom, '1', f'{work}/v{i}', f'states={work}/s{i}', 'turn=' + turn], stdout=subprocess.DEVNULL))
for p in ps: p.wait()
good = 0; bad = []
for i, q in enumerate(parts):
    for k, f in enumerate(q):
        a, b = ppm(f'{work}/v{i}_{k + 1:05d}.ppm'), mame_picture(f[:-3] + 'pix')
        if turn == '1': a = a[::-1, ::-1]
        d = (a != b).any(2)
        if d.any(): y, x = np.nonzero(d); bad.append((int(d.sum()), f, f'v{i}_{k + 1:05d}', (int(x.min()), int(x.max()), int(y.min()), int(y.max()))))
        else: good += 1
print(f'{good} of {len(fs)} pictures equal')
for b in sorted(bad)[-12:]: print(*b)
