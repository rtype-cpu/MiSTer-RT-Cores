#!/usr/bin/env python3
"""make_rom.py pinbo|pinboa|pinbos|lasso zip out.bin: the ROM image as the .mra file makes it."""
import sys, zipfile
g, z, out = sys.argv[1:]; z = zipfile.ZipFile(z); r = z.read
S = {'pinbo': 'rom2.b7 rom3.e7 rom4.h7 rom5.j7 rom1.s8 rom6.a1 rom8.c1 rom7.d1',
     'pinboa': 'rom2.b7 pinboa/6.bin pinboa/5.bin pinboa/4.bin pinboa/8.bin rom6.a1 rom8.c1 pinboa/2.bin',
     'pinbos': 'pinbos/b4.bin pinboa/6.bin pinbos/b6.bin pinbos/b7.bin pinboa/8.bin rom6.a1 rom8.c1 rom7.d1'}
if g == 'lasso':
    b = (r('wm3') + r('wm4')).ljust(0x8000, b'\0') + (r('wmc') + r('wmb') + r('wma')).ljust(0x4000, b'\0') + r('wm5').ljust(0x4000, b'\0')
    b += r('wm1').ljust(0x4000, b'\0') + r('wm2').ljust(0x4000, b'\0') + bytes(0x4000) + r('82s123.69') + r('82s123.70')
else:
    f = [r(n) for n in S[g].split()]
    b = b''.join(f[:5]).ljust(0x10000, b'\0') + b''.join(f[5:]) + r('red.l10') + r('green.k10') + r('blue.n10')
open(out, 'wb').write(b); print(g, hex(len(b)))
