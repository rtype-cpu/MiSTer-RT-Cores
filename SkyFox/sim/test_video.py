#!/usr/bin/env python3
"""test_video.py <rom image> <capture folder> [step] : the picture circuit, fed with MAME's
memory of every step-th captured frame, against MAME's picture. Runs in 4 processes."""
import glob, os, subprocess, sys
import numpy as np
from lib import mame_picture, ppm, HERE
rom, cap, step = sys.argv[1], sys.argv[2], int(sys.argv[3]) if len(sys.argv) > 3 else 1
files = [f for f in sorted(glob.glob(cap + '/f*.ram')) if os.path.exists(f[:-3] + 'pix')][::step]
tmp = cap + '/video_test'; os.makedirs(tmp, exist_ok=True)
def one(k):
    part = files[k::4]
    if not part: return None
    with open(f'{tmp}/s{k}', 'wb') as o:
        for f in part[:1] + part: b = open(f, 'rb').read(); o.write(b[0x1000:0x1500] + b[0x2000:0x2001])
    return subprocess.Popen([HERE + '/obj/tb', rom, '1', f'{tmp}/c{k}', f'states={tmp}/s{k}'])
for p in [one(k) for k in range(4)]:
    if p: assert p.wait() == 0
same = 0; bad = []
for i, f in enumerate(files):
    core = ppm(f'{tmp}/c{i % 4}_{i // 4 + 1:05d}.ppm'); d = (core != mame_picture(f[:-3] + 'pix')).any(axis=2).sum()
    if d: bad.append((os.path.basename(f), int(d)))
    else: same += 1
print(f'{same} of {len(files)} pictures equal', bad[:20])
