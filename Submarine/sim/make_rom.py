#!/usr/bin/env python3
"""make_rom.py sub.zip rom.bin : the ROM image that the .mra puts together"""
import sys, zipfile, zlib
z = zipfile.ZipFile(sys.argv[1]); by = {i.CRC: z.read(i) for i in z.infolist()}
P = [0x6875b31d, 0xbc7f8f43, 0x3546c226, 0x61536a97, 0x8d176ba0, 0x0677cf3a, 0x9a4cd1a0, 0x63173e65, 0x3898d1a8, 0x304e2145,
     0x339afa95, 0x3c834094, 0x8df9cefe, 0x0024b5dd, 0x9072d259, 0x9072d259, 0x307aa2cf, 0x351e1ef8, 0x351e1ef8]
d = b''.join(by[c] for c in P); assert len(d) == 0x24B00, hex(len(d))
open(sys.argv[2], 'wb').write(d)
