"""Pictures of MAME and of the simulation in the same form"""
import os
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__))
def mame_picture(f):
    return np.fromfile(f, np.uint8).reshape(192, 256, 4)[:, :, 2::-1]
def ppm(f):
    b = open(f, 'rb').read(); h, d = b.split(b'\n', 1); w, n = map(int, h.split()[1:3])
    return np.frombuffer(d, np.uint8).reshape(n, w, 3)
