#!/usr/bin/env python3
# make_rom.py <quasar.zip> <output folder>: one file per set in the order the core loads it
import sys, zipfile, os, zlib
P = '20a7feaf c14af4a1 3f051d8b e14d04ed f2113222 f7f1267d 772004eb 7a87b6f3 ef87c2cb be6c4f84'.split()
G, C, S = 'deb2f4a9 76222f30 fd0a36e9'.split(), '1ab8633d', '9e489768'
data = {}
with zipfile.ZipFile(sys.argv[1]) as f:
    for i in f.infolist():
        if not i.is_dir():
            d = f.read(i); data['%08x' % zlib.crc32(d)] = d
os.makedirs(sys.argv[2], exist_ok=True)
for n, l in (('quasar', P), ('quasara', P[:9] + ['a31c0435'])):
    b = bytearray(0x8800)
    for i in range(5):
        p = data[l[i]]; b[i * 0x400:i * 0x400 + 0x400] = p[:0x400]; b[0x4000 + i * 0x400:0x4400 + i * 0x400] = p[0x400:]
        b[0x2000 + i * 0x400:0x2400 + i * 0x400] = data[l[5 + i]]
    for i in range(3): b[0x6000 + i * 0x800:0x6800 + i * 0x800] = data[G[i]]
    b[0x7800:0x7A00] = data[C]; b[0x8000:0x8800] = data[S]
    open(os.path.join(sys.argv[2], n + '.rom'), 'wb').write(b)
