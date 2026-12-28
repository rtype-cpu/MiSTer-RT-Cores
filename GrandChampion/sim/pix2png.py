#!/usr/bin/env python3
"""pix2png.py <out.png> <columns> <files...>    f*_pix.bin (MAME) or .ppm (simulation), turned as the player sees them"""
import struct, sys, zlib
def load(f):
    b = open(f, 'rb').read()
    if f.endswith('.ppm'): b = b[b.index(b'255\n') + 4:]; return [[b[(y * 256 + x) * 3:(y * 256 + x) * 3 + 3] for x in range(256)] for y in range(224)]
    return [[bytes((b[(y * 256 + x) * 4 + 2], b[(y * 256 + x) * 4 + 1], b[(y * 256 + x) * 4])) for x in range(256)] for y in range(224)]
def ccw(p): return [[p[y][255 - r] for y in range(224)] for r in range(256)]
out, cols = sys.argv[1], int(sys.argv[2]); P = [ccw(load(f)) for f in sys.argv[3:]]
while len(P) % cols: P.append([[b'\x40\x40\x40'] * 224] * 256)
rows = []
for i in range(0, len(P), cols):
    for r in range(256): rows.append(b'\0' + b'\xff\0\xff'.join(b''.join(p[r]) for p in P[i:i + cols]))
    rows.append(b'\0' + b'\xff\0\xff' * (225 * cols - 1))
w, h = 225 * cols - 1, len(rows)
def ch(t, d): return struct.pack('>I', len(d)) + t + d + struct.pack('>I', zlib.crc32(t + d))
open(out, 'wb').write(b'\x89PNG\r\n\x1a\n' + ch(b'IHDR', struct.pack('>IIBBBBB', w, h, 8, 2, 0, 0, 0)) + ch(b'IDAT', zlib.compress(b''.join(rows))) + ch(b'IEND', b''))
