#!/usr/bin/env python3
"""make_rom.py darwin.zip rom.bin : the ROM image that the .mra puts together"""
import sys, zipfile
z = zipfile.ZipFile(sys.argv[1]); by = {i.CRC: z.read(i) for i in z.infolist()}
P = (0x0eabf21c, 0xe771f864, 0x97ac052c, 0x2a9fb208, 0x6b580d58, 0x067b4cf5, 0x57d0350d, 0x559a71ab, 0x15a16973, 0x487a014c, 0x548ce2d1, 0xfaba5fef, 0x89b952ef, 0xd595e91d)
d = b''.join(by[c] for c in P); assert len(d) == 0x56200, hex(len(d))
open(sys.argv[2], 'wb').write(d)
