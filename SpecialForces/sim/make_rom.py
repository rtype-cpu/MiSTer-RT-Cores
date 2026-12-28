#!/usr/bin/env python3
"""make_rom.py <zip> rom.bin : the ROM image that the .mra puts together"""
import sys, zipfile
z = zipfile.ZipFile(sys.argv[1]); by = {i.CRC: z.read(i) for i in z.infolist()}
one = 0x1e9b8d26 in by
P = (0x1e9b8d26, 0x68c28bcb, 0xdfb18c81) if one else (0x87f9bb6c, 0x7aba051a, 0xefeed826)
d = b''.join(by[c] for c in P + (0xc1ea2b17, 0xfe5501f0, 0xf6a113bd, 0x42857a7a, 0xb3751a25, 0x1026d438, 0x9735998d)); assert len(d) == 0x9300, hex(len(d))
open(sys.argv[2], 'wb').write(d)
