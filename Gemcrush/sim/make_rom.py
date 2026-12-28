#!/usr/bin/env python3
"""make_rom.py gemcrush.zip rom.bin : the ROM image that the .mra puts together"""
import sys, zipfile
z = zipfile.ZipFile(sys.argv[1]); by = {i.CRC: z.read(i) for i in z.infolist()}
d = by[0xe1431390] + by[0x5b9e7a6e]
if len(sys.argv) > 3:   # for long comparisons: the six "ld a,r" (a number that changes with every instruction) read the frame counter 90c4 instead
    d = bytearray(d); d[0x28:0x2C] = b'\x3a\xc4\x90\xc9'
    for p in (0x1FBF1, 0x1FC31, 0x3023A, 0x394E0, 0x3C576, 0x3D4FE): assert d[p:p+2] == b'\xed\x5f'; d[p:p+2] = b'\xef\x00'
assert len(d) == 0xC0000; open(sys.argv[2], 'wb').write(d)
