"""Follows an MRA file as MiSTer does: make_rom.py file.mra <zip folder> out.bin
Output: the board byte (index 1), then the stream of index 0."""
import sys, zipfile, zlib, os, xml.etree.ElementTree as ET
mra, d, out = sys.argv[1:]; r = ET.parse(mra).getroot(); res = {}
for rom in r.findall('rom'):
    files = {}
    for z in (rom.get('zip') or '').split('|'):
        if z and os.path.exists(f'{d}/{z}'):
            zf = zipfile.ZipFile(f'{d}/{z}')
            for n in zf.namelist(): files['%08x' % zlib.crc32(zf.read(n))] = zf.read(n)
    o = b''
    for e in rom:
        if e.tag == 'interleave':
            low, high = (files[p.get('crc')] for p in sorted(e, key=lambda p: p.get('map')))
            o += bytes(v for x in zip(low, high) for v in x)
        elif e.get('crc'): o += files[e.get('crc')]
        else: o += bytes.fromhex(e.text)
    res[rom.get('index')] = o
open(out, 'wb').write(res['1'] + res['0']); print(r.findtext('setname'), len(res['0']))
