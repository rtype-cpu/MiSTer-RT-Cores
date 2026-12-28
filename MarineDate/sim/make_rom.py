#!/usr/bin/env python3
"""make_rom.py marinedt.zip rom.bin : the ROM image that the .mra puts together"""
import sys, zipfile
f = zipfile.ZipFile(sys.argv[1]); z = {i.CRC: i for i in f.infolist()}
g = lambda *c: b''.join(f.read(z[x]) for x in c)
d  = g(0xad09f04d, 0x555a2b0f, 0x2abc79b3, 0xbe928364, 0x44cd114a, 0xa7e2c69b, 0xb85d1f9a) + b'\xff' * 0x800
d += g(0x50d66dd7, 0xb41251e3, 0xf4c349ca) + b'\xff' * 0x800 + g(0x7c6486d5, 0x17817044)
d += g(0xf75f4e3a, 0xcd3ab489, 0x92c868bc, 0x13261a02)
assert len(d) == 0x8080, hex(len(d))
open(sys.argv[2], 'wb').write(d)
