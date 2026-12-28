#!/usr/bin/env python3
"""make_rom.py mightguy.zip rom.bin : the ROM image that the .mra puts together"""
import sys, zipfile
z = zipfile.ZipFile(sys.argv[1]); by = {i.CRC: z.read(i) for i in z.infolist()}
P = [0xbc8e4557, 0xfb73d684, 0xb14b6ab8, 0x576183ea, 0x1a5d2bb1, 0xe79ea66f, 0xb9f64c6f, 0x84d29e76, 0xf7bb8d82, 0x17874300,
     0x6ff88615, 0x29f6eb44, 0xc4cf0bdd, 0x5b3b8a9b, 0x6c072a64, 0x19b66ac6, 0xd9c45126]
d = b''.join(by[c] for c in P)
d = d[:0x32000] + d[0x32000:0x36000] + d[0x36000:]; assert len(d) == 0x36500, hex(len(d))
open(sys.argv[2], 'wb').write(d)
