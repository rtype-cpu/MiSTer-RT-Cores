#!/usr/bin/env python3
"""make_rom.py <folder with gomoku.zip> <output file>: the ROM image in the order of the .mra"""
import sys, zipfile
z = zipfile.ZipFile(sys.argv[1] + '/gomoku.zip'); r = lambda n: z.read('rj_' + n)
d = r('1.7a') + r('2.7c') + r('3.7d') + r('4.7f') + r('5.4e') + bytes(0x800)
d += r('6.4r') + r('7.3c') + r('prom.8n') + r('prom.7p') + r('prom.7r') + r('prom.1m') + r('prom.1l')
assert len(d) == 0x7340; open(sys.argv[2], 'wb').write(d)
