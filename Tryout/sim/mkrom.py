#!/usr/bin/env python3
# mkrom.py tryout.zip rom.bin : the ROMs in the order of the .mra
import sys,zipfile
z=zipfile.ZipFile(sys.argv[1])
o=b''.join(z.read(n) for n in 'ch10-1.bin ch11.bin ch12.bin ch00-1.bin ch13.bin ch09.bin ch08.bin ch07.bin ch06.bin ch05.bin ch04.bin ch03.bin ch02.bin ch01.bin ch14.bpr'.split())
assert len(o)==0x38020; open(sys.argv[2],'wb').write(o)
