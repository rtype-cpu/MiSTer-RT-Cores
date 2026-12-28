"""Pictures of MAME and of the simulation in the same form: three bits for each colour"""
import numpy as np
LUT = np.full(256, 99, np.uint8)
for i in range(8): LUT[(i << 1) * 17] = i
def mame_picture(f):
    a = np.fromfile(f, np.uint8).reshape(240, 256, 4)
    return LUT[a[:, :, 2::-1]]
def ppm(f):
    b = open(f, 'rb').read(); h, d = b.split(b'\n', 1); w, n = map(int, h.split()[1:3])
    return np.frombuffer(d, np.uint8).reshape(n, w, 3) >> 5
