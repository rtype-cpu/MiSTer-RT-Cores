#!/usr/bin/env python3
"""make_rom.py <trvmstr.zip> <folder>: ROM image of every set, put together from the .mra files as the MiSTer does it"""
import glob, os, sys, zipfile
import xml.etree.ElementTree as ET
H = os.path.dirname(os.path.abspath(__file__)); z = zipfile.ZipFile(sys.argv[1]); by = {i.CRC: i for i in z.infolist()}
for m in glob.glob(H + '/../releases/*.mra'):
    t = ET.parse(m); d = b''
    for r in t.findall('rom'):
        if r.get('index') != '0': continue
        for p in r.findall('part'):
            if p.get('crc'):
                b = z.read(by[int(p.get('crc'), 16)]); o = int(p.get('offset', '0'), 0); d += b[o:o + int(p.get('length', str(len(b))), 0)]
            else: d += bytes.fromhex(p.text) * int(p.get('repeat', '1'), 0)
    n = t.findtext('setname'); print(n, hex(len(d))); assert len(d) == 0x28200
    open(f'{sys.argv[2]}/{n}.bin', 'wb').write(d)
