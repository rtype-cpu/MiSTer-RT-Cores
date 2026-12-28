#!/usr/bin/env python3
"""make_rom.py ppking.zip rom.bin : the ROM image that the .mra puts together"""
import sys, zipfile
z = zipfile.ZipFile(sys.argv[1]); by = {i.filename.split('/')[-1].lower(): z.read(i) for i in z.infolist()}
d = b''.join(by[n] for n in ('q1_1.a1 q1_2.b1 q0_3.c1 q0_4.d1 q0_5.e1 q0_17.6f q0_16.6e q0_19.5n q0_18.5m q0_15.1r '
	'q0_12.1j q0_13.1k q0_14.1m q0_6.k1 q0_7.l1 q0_8.m1 q0_9.p1 q0_10.r1').split())
assert len(d) == 0x26000, hex(len(d)); open(sys.argv[2], 'wb').write(d)
