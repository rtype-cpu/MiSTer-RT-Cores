"""Reads the pictures of MAME and of the simulation.

MAME shifts every colour so that the darkest and the lightest of the palette reach black and
white (normalize_range). The core has the plain sum of the resistors. Both give one colour per PROM byte,
so MAME's picture is turned into the core's colours before they are compared."""
import os, numpy as np
here = os.path.dirname(os.path.abspath(__file__))
IMG = os.environ.get('IMG', os.path.join(here, 'roms')) + '/carjmbre.bin'
def core_colours():
    r = []
    for c in open(IMG, 'rb').read()[0xf000:0xf040]:
        d3 = lambda b: 0x21 * (b & 1) + 0x47 * (b >> 1 & 1) + 0x97 * (b >> 2 & 1)
        r.append((d3(c & 7), d3(c >> 3 & 7), 0x52 * (c >> 6 & 1) + 0xad * (c >> 7)))
    return r
def table(cap):
    t = {}
    for m, c in zip(open(cap + '/palette.txt').read().split(), core_colours()):
        assert t.setdefault(int(m, 16), c) == c, 'two colours became one in MAME'
    return t
def mame(f, t):
    a = np.frombuffer(open(f, 'rb').read(), np.uint8).reshape(224, 256, 4).astype(np.uint32)
    u, i = np.unique(a[:, :, 2] << 16 | a[:, :, 1] << 8 | a[:, :, 0], return_inverse=True)
    return np.array([t[int(x)] for x in u], np.uint8)[i.reshape(224, 256)]
def ppm(f): return np.frombuffer(open(f, 'rb').read()[-256 * 224 * 3:], np.uint8).reshape(224, 256, 3)
