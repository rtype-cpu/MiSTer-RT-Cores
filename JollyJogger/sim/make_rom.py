#!/usr/bin/env python3
"""make_rom.py zip_folder out_folder: writes the image each .mra makes, found by CRC in the zips."""
import glob, os, sys, zipfile, xml.etree.ElementTree as ET
here = os.path.dirname(os.path.abspath(__file__))
byc = {}
for z in glob.glob(os.path.join(sys.argv[1], '*.zip')):
    with zipfile.ZipFile(z) as f:
        for i in f.infolist():
            if i.file_size: byc.setdefault(i.CRC, (z, i.filename))
os.makedirs(sys.argv[2], exist_ok=True)
for m in sorted(glob.glob(os.path.join(here, '../releases/*.mra'))):
    r = ET.parse(m).getroot(); name = r.findtext('setname')
    for rom in r.findall('rom'):
        idx = rom.get('index'); out = b''; miss = []
        if idx == '1': continue
        for p in rom.findall('part'):
            if p.get('repeat'): out += bytes.fromhex(p.text) * int(p.get('repeat'), 0)
            else:
                z = byc.get(int(p.get('crc'), 16))
                if not z: miss.append(p.get('name')); continue
                d = zipfile.ZipFile(z[0]).read(z[1]); o = int(p.get('offset') or '0', 0); n = int(p.get('length') or '0', 0) or len(d); out += d[o:o + n]
        open(os.path.join(sys.argv[2], name + '.bin'), 'wb').write(out)
        print(name, idx, hex(len(out)), 'MISSING ' + ' '.join(miss) if miss else 'ok')
