#!/usr/bin/env python3
"""make_rom.py <thedeep.zip> <folder>: the images that the .mra files make, for the simulation"""
import sys, zipfile, zlib
z = zipfile.ZipFile(sys.argv[1]); by_crc = {i.CRC: i for i in z.infolist()}
SETS = {'thedeep': (0x7480b7a5, 0xc630aece, 0x196e23d1), 'rundeep': (0xc9c9e194, 0x931f4e67, 0x5d29e4b9)}
for name, (fix, bank, text) in SETS.items():
    order = [fix, 0xc4e848c4, bank, text, 0x0b886dad, 0xf305c8d5, 0xf61a9686, -0xc00,
             0xc5624f6b, 0xc76768c1, 0x98adea78, 0x76ea7dd1, 0x6bf5d819, 0xe56be2fe, 0x4db02c3c, 0x1add423b]
    d = b''.join(bytes(-c) if c < 0 else z.read(by_crc[c]) for c in order)
    assert len(d) == 0xA6000, hex(len(d))
    open(f'{sys.argv[2]}/{name}.bin', 'wb').write(d)
