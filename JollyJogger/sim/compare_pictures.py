#!/usr/bin/env python3
"""compare_pictures.py <capture folder> <simulation prefix>: the pictures of a whole run (mame=N)
against MAME's. MAME draws a frame at once at its end, the core line by line."""
import glob, os, sys, numpy as np
cap, sim = sys.argv[1:3]
blue = np.arange(256, dtype=np.uint8); blue[[0x4f, 0xa8, 0xf7]] = 0x52, 0xad, 0xff       # see test_video.py
n = same = 0; d = []
for f in sorted(glob.glob(sim + '_*.ppm')):
    k = int(f[-9:-4]); g = f'{cap}/f{k:05d}_pix.bin'
    if not os.path.exists(g): continue
    a = np.frombuffer(open(g, 'rb').read(), np.uint8).reshape(-1, 4)[:, 2::-1].copy(); a[:, 2] = blue[a[:, 2]]
    b = np.frombuffer(open(f, 'rb').read()[-256 * 224 * 3:], np.uint8).reshape(-1, 3)
    x = int((a != b).any(1).sum()); n += 1; same += x == 0
    if x: d.append((k, x))
print(f'{same} of {n} pictures equal, others (frame, dots of 57,344): {d}')
