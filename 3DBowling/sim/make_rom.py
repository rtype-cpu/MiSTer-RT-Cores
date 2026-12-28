#!/usr/bin/env python3
"""make_rom.py bowl3d.zip rom.bin : the ROMs in the order of the .mra"""
import sys, zipfile
z = zipfile.ZipFile(sys.argv[1])
open(sys.argv[2], 'wb').write(b''.join(z.read('b3d.' + n) for n in 'h8 h9 h10 h11 h12 e15 a5 a13'.split()))
