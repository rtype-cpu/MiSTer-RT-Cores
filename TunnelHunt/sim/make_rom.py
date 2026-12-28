"""Follows an MRA file as MiSTer does: make_rom.py file.mra <zip folder> out.bin (stream of index 0)"""
import sys, zipfile, zlib, os, xml.etree.ElementTree as ET
mra, d, out = sys.argv[1:]; r = ET.parse(mra).getroot()
for rom in r.findall('rom'):
    if rom.get('index') != '0': continue
    files = {}
    for z in (rom.get('zip') or '').split('|'):
        if z and os.path.exists(f'{d}/{z}'):
            zf = zipfile.ZipFile(f'{d}/{z}')
            for n in zf.namelist(): files['%08x' % zlib.crc32(zf.read(n))] = zf.read(n)
    o = b''.join(files[e.get('crc')] if e.get('crc') else bytes.fromhex(e.text) for e in rom)
    open(out, 'wb').write(o); print(r.findtext('setname'), len(o))
