#!/usr/bin/env python3
"""make_rom.py skyarmy.zip rom.bin : the ROM image that the .mra puts together"""
import sys, zipfile
z = zipfile.ZipFile(sys.argv[1]); by = {i.CRC: z.read(i) for i in z.infolist()}
P = [0x46507488, 0x0417653e, 0x95485e56, 0x843783df, 0x3b0e0f7c, 0x5ccfd782, 0x6ac6bd98, 0xcada7682, 0xc721220b]
d = b''.join(by[c] for c in P); assert len(d) == 0xA020, hex(len(d))
open(sys.argv[2], 'wb').write(d)
