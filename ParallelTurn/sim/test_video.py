#!/usr/bin/env python3
"""test_video.py <rom image> <mame folder> [numbers ...]: the picture circuit fed with
MAME's memory of those pictures, against MAME's picture. Also turned by the added flip."""
import os, subprocess, sys, tempfile
import numpy as np
here = os.path.dirname(os.path.abspath(__file__)); rom, cap = sys.argv[1:3]; tb = os.environ.get('TB', here + '/obj/tb')
ok = turned = 0; ks = [int(k) for k in sys.argv[3:]]
with tempfile.TemporaryDirectory() as t:
    for k in ks:
        a = np.fromfile(f'{cap}/f{k:05d}.pix', np.uint8).reshape(224, 256, 4)[:, :, 2::-1]
        for flip in 0, 1:
            subprocess.run([tb, rom, '3', t + '/v', f'state={cap}/f{k:05d}.ram', 'first=3', f'flip={flip}'], stdout=subprocess.DEVNULL)
            b = np.fromfile(t + '/v_00003.rgb', np.uint8).reshape(224, 256, 3)
            if flip: b = b[::-1, ::-1]; turned += (a == b).all()
            else:
                ok += (a == b).all()
                if (a != b).any(): print(k, (a != b).any(2).sum(), 'dots differ')
print(f'{ok} of {len(ks)} pictures equal, {turned} equal when turned by the added flip')
