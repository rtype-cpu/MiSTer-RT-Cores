#!/usr/bin/env python3
"""make_rom.py ohpaipee.zip out.bin [mame]: the ROM image as the .mra file makes it.
With "mame" the two checks are taken out as MAME does it."""
import sys, zipfile
r = zipfile.ZipFile(sys.argv[1]).read
b = bytearray(r('02.3h') + r('01.2k') + b''.join(r(f'{n:02d}.8{c}') for n, c in zip(range(3, 12), 'cdffhjklm')))
if len(sys.argv) > 3:
    for i in (0xe4, 0xe5, 0xe6, 0x25c, 0x25d): b[i] = 0
open(sys.argv[2], 'wb').write(b); print(hex(len(b)))
