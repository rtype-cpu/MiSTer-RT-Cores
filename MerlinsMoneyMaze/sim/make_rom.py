#!/usr/bin/env python3
"""make_rom.py merlinmm.zip rom.bin : the ROM image that the .mra puts together"""
import sys, zipfile
z = zipfile.ZipFile(sys.argv[1]); d = b''.join(z.read(n) for n in ('merlinmm.ic2', 'merlinmm.7h', 'merl_sp.12c', 'merlinmm.3j', 'pingpong.5h', 'pingpong.11j'))
assert len(d) == 0x8220; open(sys.argv[2], 'wb').write(d)
