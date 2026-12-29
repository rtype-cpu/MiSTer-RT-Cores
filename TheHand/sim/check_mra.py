#!/usr/bin/env python3
"""check_mra.py file.mra zipdir image: the .mra must give the image the simulation uses."""
import sys, zipfile, zlib, xml.etree.ElementTree as E, os
r = E.parse(sys.argv[1]).getroot().find('rom[@index="0"]'); out = b''; files = {}
for z in r.get('zip').split('|'):
    if os.path.exists(f'{sys.argv[2]}/{z}'):
        f = zipfile.ZipFile(f'{sys.argv[2]}/{z}'); files.update({zlib.crc32(f.read(n)): f.read(n) for n in f.namelist()})
for p in r:
    out += files[int(p.get('crc'), 16)] if p.get('crc') else bytes.fromhex(p.text) * int(p.get('repeat'), 16)
print(sys.argv[1], len(out), 'same' if out == open(sys.argv[3], 'rb').read() else 'DIFFERENT')
