#!/usr/bin/env python3
"""make_rom.py fcombat.zip rom.bin : the ROM image that the .mra puts together"""
import sys, zipfile
z = zipfile.ZipFile(sys.argv[1]); by = {i.CRC: z.read(i) for i in z.infolist()}
P = [0x30cb0c14, 0xe8511da0, 0xa0cc1216, 0x97282729, 0xe810941e, 0xf95988e6, 0x908f154c, 0x96194ca7, 0xefe098ab, 0x401061b5,
     0x9a348250, 0x768ac120, 0xac9049f6, 0x7ac480f0]
d = b''.join(by[c] for c in P); assert len(d) == 0x26320, hex(len(d))
open(sys.argv[2], 'wb').write(d)
