#!/usr/bin/env python3
"""make_rom.py commsega.zip rom.bin : the ROM image that the .mra puts together"""
import sys, zipfile
z = zipfile.ZipFile(sys.argv[1]); by = {i.CRC: z.read(i) for i in z.infolist()}
P = [0x92de3405, 0xf14e2f9a, 0x941dbf48, 0xe0ac69b4, 0xbc56ebd0, 0x588b4210, 0xe8e374f9, 0xcf07fd5e, 0xae7fd962, 0x0b756e30, 0xf69e585a]
d = b''.join(by[c] for c in P); assert len(d) == 0x8220, hex(len(d))
open(sys.argv[2], 'wb').write(d)
