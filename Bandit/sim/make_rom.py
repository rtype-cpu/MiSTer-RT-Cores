#!/usr/bin/env python3
"""make_rom.py game.mra zip rom.bin : puts the ROM image together as MiSTer does"""
import sys, zipfile
import xml.etree.ElementTree as E
z = zipfile.ZipFile(sys.argv[2]); by = {i.CRC: z.read(i) for i in z.infolist()}
o = bytearray()
for p in E.parse(sys.argv[1]).getroot().find('rom'):
    if p.tag == 'part':
        o += by[int(p.get('crc'), 16)] if p.get('crc') else bytes.fromhex(p.text) * int(p.get('repeat', 1)); continue
    n = int(p.get('output')) // 8; q = [(by[int(s.get('crc'), 16)], s.get('map')[::-1].index('1')) for s in p]
    b = bytearray(n * len(q[0][0]))
    for d, k in q: b[k::n] = d
    o += b
assert len(o) == 0x1A0000, hex(len(o))
open(sys.argv[3], 'wb').write(o)
