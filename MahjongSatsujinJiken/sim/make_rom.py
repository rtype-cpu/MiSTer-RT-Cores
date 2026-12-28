#!/usr/bin/env python3
"""make_rom.py msjiken.zip|telmahjn.zip out.bin: the ROM image as the .mra file makes it."""
import sys, zipfile
z = zipfile.ZipFile(sys.argv[1]); r = z.read
if 'msjn_11.bin' in z.namelist():
    b = r('msjn_11.bin') + r('msjn_12.bin') + bytes(0x10000)
    b += b''.join(r(f'msjn_{n}.bin') for n in '01 02 03 04 05 06 07 08 10r 10 04r 05r 06r 07r 08r 09r 09 09'.split())
else:
    b = r('telm_03.bin') + r('telm_02.bin') + r('telm_01.bin') + b''.join(r(f'telm_{n:02d}.bin') for n in range(4, 20)) + r('telm_m1.bin')[0x20000:]
open(sys.argv[2], 'wb').write(b); print(hex(len(b)))
