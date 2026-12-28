#!/usr/bin/env python3
"""make_rom.py gundealr.zip set rom.bin : the ROM image that the .mra puts together"""
import sys, zipfile
z = zipfile.ZipFile(sys.argv[1]); by = {i.CRC: z.read(i) for i in z.infolist()}
P = {'gundealr': (0x5797e830, 0x01f99de2, 0x7874ec41), 'gundealra': (0xd87e24f1, 0x836cf1a3, 0x4b5fb53c), 'gundealrt': (0x1d951292, 0x01f99de2, 0x508ed0d0),
     'gundealrbl': (0x7981751e, 0x01f99de2, 0x7874ec41), 'gundealrbl2': (0x91be1d98, 0x01f99de2, 0x7cbb2b1e)}[sys.argv[2]]
d = b''.join(by[c] for c in P); assert len(d) == 0x40000, hex(len(d))
open(sys.argv[3], 'wb').write(d)
