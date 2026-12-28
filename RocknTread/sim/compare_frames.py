#!/usr/bin/env python3
"""Finds MAME's pictures among the ones the board simulation wrote.
usage: compare_frames.py <capture folder> <tb_board output folder> [diff picture folder]
The two start at slightly different times, so every simulated picture is tried."""
import sys, os, glob, re
import numpy as np
cap, sim = sys.argv[1:3]
S = {}
for f in glob.glob(os.path.join(sim, "s*.ppm")):
    b = open(f, "rb").read(); h = b.split(b"\n", 1); w, hh = map(int, h[0].split()[1:3])
    S[int(re.findall(r"s(\d+)", os.path.basename(f))[0])] = np.frombuffer(h[1], np.uint8).reshape(hh, w, 3)
if not S: sys.exit("no simulated pictures")
for f in sorted(glob.glob(os.path.join(cap, "f*_pix_*.raw"))):
    n, w, h = map(int, re.findall(r"f(\d+)_pix_(\d+)x(\d+)", os.path.basename(f))[0])
    m = np.frombuffer(open(f, "rb").read(), np.uint8).reshape(h, w, 4)[:, :, 2::-1]
    best = min(((int((m != s).any(2).sum()), abs(k - n), k) for k, s in S.items() if s.shape == m.shape), default=None)
    if best is None or best[1] > 200: continue
    print("MAME frame %5d  nearest simulated %5d  %6d of %d dots differ" % (n, best[2], best[0], w * h))
    if len(sys.argv) > 3 and best[0]:
        from PIL import Image
        os.makedirs(sys.argv[3], exist_ok=True); s = S[best[2]]; d = np.where((m != s).any(2)[..., None], 255, 0).astype(np.uint8).repeat(3, 2)
        Image.fromarray(np.concatenate([m, s, d], 1)).save(os.path.join(sys.argv[3], "f%05d.png" % n))
