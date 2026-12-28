#!/usr/bin/env python3
# make_rom.py cfarm.zip rom.bin : the image that the .mra makes
import sys, zipfile
z = zipfile.ZipFile(sys.argv[1]); o = bytearray()
def pair(a, b):
    a, b = z.read(a), z.read(b); d = bytearray(2 * len(a)); d[0::2] = a; d[1::2] = b; return d
for a, b in (('cf-gr1.bin', 'cf-gr2.bin'), ('cf-gr4.bin', 'cf-gr3.bin'), ('cf-gr6.bin', 'cf-gr5.bin'), ('cf-v2-vc8.bin', 'cf-v2-vc9.bin')): o += pair(a, b)
for n in ('cf-s-u20.bin', 'cf-s-u21.bin', 'cf-s-u18.bin'): o += z.read(n)
o += bytes(0x80000); open(sys.argv[2], 'wb').write(o); print(hex(len(o)))
