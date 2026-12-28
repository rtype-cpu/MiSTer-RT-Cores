"""Pictures of MAME and of the simulation in the same form"""
import os
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__))
CORE = [0, 13, 22, 34, 62, 76, 86, 100, 122, 137, 150, 165, 207, 225, 237, 255]     # as in board.sv
def _level(i):
    g = v = 0
    for b, r in enumerate((1200, 680, 220, 110)):
        r += 50 * (i >> b & 1); g += 1 / r; v += (4.0 if i >> b & 1 else 0.05) / r
    return int(v / g * 255 / 5 + 0.4)
LUT = np.zeros(256, np.uint8) + 1
for i in range(16): LUT[_level(i)] = CORE[i]
def mame_picture(f):
    a = np.fromfile(f, np.uint8).reshape(224, 320, 4)
    return LUT[a[:, :, 2::-1]]
def ppm(f):
    b = open(f, 'rb').read(); h, d = b.split(b'\n', 1); w, n = map(int, h.split()[1:3])
    return np.frombuffer(d, np.uint8).reshape(n, w, 3)
