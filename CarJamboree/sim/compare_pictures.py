#!/usr/bin/env python3
"""compare_pictures.py <capture folder> <simulation prefix>: the pictures of a whole run (mame=N)
against MAME's. MAME draws a frame at once at its end, the core line by line."""
import glob, os, sys, lib
cap, sim = sys.argv[1:3]; T = lib.table(cap)
n = same = 0; d = []
for f in sorted(glob.glob(sim + '_*.ppm')):
    k = int(f[-9:-4]); g = f'{cap}/f{k:05d}_pix.bin'
    if not os.path.exists(g): continue
    x = int((lib.mame(g, T) != lib.ppm(f)).any(2).sum()); n += 1; same += x == 0
    if x: d.append((k, x))
print(f'{same} of {n} pictures equal, others (frame, dots of 57,344): {d}')
