"""pictures.py in.vid out.png [number ...] [cab]: shows saved pictures of tb, as the player sees them
(row = column). Reads the PROMs of the ROM image for files with one byte per half pixel."""
import sys, numpy as np
from PIL import Image
sys.path.insert(0, __file__.rsplit('/', 1)[0])
from colour_table import level
def palette(rom):
    d, c = rom[0x3800:0x3820], rom[0x3820:0x3840]
    out = np.zeros((256, 3), np.uint8)
    for i in range(256):
        s, n = i >> 4, i & 15; r, g, b = c[n] >> 4, d[n] & 15, d[n] >> 4
        low = 12 - bin(r).count('1') - bin(g).count('1') - bin(b).count('1')
        out[i] = [round(level(s, low, x)) for x in (r, g, b)]
    return out
def load(f, rom):
    a = np.fromfile(f, np.uint8); a = a[:a.size // (239 * 512) * 239 * 512]
    return palette(open(rom, 'rb').read())[a.reshape(-1, 239, 512)]
if __name__ == '__main__':
    f, rom, out = sys.argv[1:4]; v = load(f, rom); n = [int(x) for x in sys.argv[4:]] or range(len(v))
    p = [np.transpose(v[i], (1, 0, 2))[::2] for i in n]          # x = board row, y = board pixel
    c = 6; p += [np.zeros_like(p[0])] * (-len(p) % c)
    Image.fromarray(np.vstack([np.hstack([np.pad(q, ((0, 6), (0, 6), (0, 0)), constant_values=90) for q in p[i:i + c]]) for i in range(0, len(p), c)])).save(out)
