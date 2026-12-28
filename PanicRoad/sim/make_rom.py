#!/usr/bin/env python3
"""make_rom.py <folder with the unpacked ROMs> <out.bin> [g] : the ROM image that MiSTer makes from the .mra file"""
import sys, os
d = sys.argv[1]; r = lambda n: open(os.path.join(d, n), 'rb').read()
def mix(*n): return bytes(x for t in zip(*[r(i) for i in n]) for x in t)
prg = ('panicrg/2g.19m', 'panicrg/1g.19n') if len(sys.argv) > 3 else ('2.19m', '1.19n')
o = mix('2a.bin', '2b.bin', '2c.bin', '2d.bin') + mix('2j.bin', '2k.bin') + mix(*prg) + r('22d.bin') + r('5d.bin') + r('7d.bin') + mix('13f.bin', '15f.bin') + r('t5182.rom')
o += b''.join(r(i) for i in ('b.14c', 'a.15c', 'c.13c', '12d.bpr', '8a.bpr', '10j.bpr', 'd.9b', '10l.bpr'))
assert len(o) == 0xE6800
open(sys.argv[2], 'wb').write(o)
