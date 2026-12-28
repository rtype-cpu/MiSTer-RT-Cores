#!/usr/bin/env python3
"""Builds the 256 KB image that the core loads, from the .mra files and MAME zips.
usage: make_rom.py <zip folder> <out folder>"""
import glob, os, sys, zipfile, zlib
import xml.etree.ElementTree as ET
roms, out = sys.argv[1:3]
here = os.path.dirname(os.path.abspath(__file__))
os.makedirs(out, exist_ok=True)
for mra in sorted(glob.glob(os.path.join(here, '..', 'releases', '*.mra'))):
    r = ET.parse(mra).getroot()
    rom = [x for x in r.findall('rom') if x.get('index') == '0'][0]
    files = {}
    for z in rom.get('zip').split('|'):
        p = os.path.join(roms, z)
        if os.path.exists(p):
            for i in zipfile.ZipFile(p).infolist(): files.setdefault(i.CRC, zipfile.ZipFile(p).read(i))
    def part(p):
        if p.get('crc') is None: return bytes.fromhex(p.text.strip() if p.text else '') * int(p.get('repeat') or '1', 0)
        d = files[int(p.get('crc'), 16)]; o = int(p.get('offset') or '0', 0)
        return d[o:o + int(p.get('length') or str(len(d)), 0)]
    b = b''
    for e in rom:
        if e.tag == 'part': b += part(e)
        elif e.tag == 'interleave':
            ps = [(part(p), p.get('map')) for p in e]
            hi = [d for d, m in ps if m == '01'][0]; lo = [d for d, m in ps if m == '10'][0]
            b += bytes(x for t in zip(hi, lo) for x in t)
    assert len(b) == 0x40000, (mra, hex(len(b)))
    open(os.path.join(out, r.findtext('setname') + '.bin'), 'wb').write(b)
    print(r.findtext('setname'), f'{zlib.crc32(b):08x}')
