#!/usr/bin/env python3
"""make_rom.py hyhoo.zip|hyhoo2.zip out.bin: the ROM image as the .mra file makes it."""
import sys, zipfile
z = zipfile.ZipFile(sys.argv[1]); r = z.read; FF = b'\xff'
gfx = b''.join(r(f'hy1506-1.{i}i') for i in range(1, 5))
if 'hyhoo2.1' in z.namelist():
    b = r('hyhoo2.2') + r('hyhoo2.1') + r('hyhoo2.3') + gfx + b''.join(r(f'hyhoo2.s{i:02d}') for i in range(1, 13))
else:
    b = r('hyhoo.1') + FF * 0x8000 + r('hyhoo.2') + gfx + FF * 0x80000 + r('hyhoo.3')
open(sys.argv[2], 'wb').write(b); print(hex(len(b)))
