"""mame_pics.py in.raw out.png [number ...]: MAME pictures as the player sees them"""
import sys, numpy as np
from PIL import Image
v = np.fromfile(sys.argv[1], np.uint8).reshape(-1, 240, 256, 4)[:, :, :, 2::-1]
n = [int(x) for x in sys.argv[3:]] or range(len(v)); p = [np.transpose(v[i], (1, 0, 2)) for i in n]; c = 6
p += [np.zeros_like(p[0])] * (-len(p) % c)
Image.fromarray(np.vstack([np.hstack([np.pad(q, ((0, 6), (0, 6), (0, 0)), constant_values=90) for q in p[i:i + c]]) for i in range(0, len(p), c)])).save(sys.argv[2])
