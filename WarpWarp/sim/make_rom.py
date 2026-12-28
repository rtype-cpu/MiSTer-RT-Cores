#!/usr/bin/env python3
"""Makes ROM images for sim/obj/tb from the .mra files and MAME zips.

    make_rom.py <folder with the zips> [output folder, default sim/roms]

An image is 0x4800 bytes: program padded to 0x4000, then 0x800 bytes of
characters. Parts are found by CRC in the zips that the .mra names, clones in a
merged parent zip included. Every CRC that is missing is reported.
"""
import os, sys, zipfile, zlib
import xml.etree.ElementTree as ET
HERE = os.path.dirname(os.path.abspath(__file__))


def main():
    if len(sys.argv) < 2: sys.exit(__doc__)
    zips = sys.argv[1]
    out = sys.argv[2] if len(sys.argv) > 2 else os.path.join(HERE, 'roms')
    rel = os.path.join(HERE, '..', 'releases')
    os.makedirs(out, exist_ok=True)
    bad = 0
    for f in sorted(os.listdir(rel)):
        if not f.endswith('.mra'): continue
        x = ET.parse(os.path.join(rel, f)).getroot()
        name, parent = x.findtext('setname'), x.findtext('parent')
        rom = next(r for r in x.iter('rom') if r.get('index') == '0')
        mod = next(r for r in x.iter('rom') if r.get('index') == '1').findtext('part')
        have = {}
        for z in dict.fromkeys(rom.get('zip').split('|') + [parent + '.zip']):
            p = os.path.join(zips, z)
            if not os.path.exists(p): continue
            with zipfile.ZipFile(p) as zf:
                for i in zf.infolist():
                    if not i.is_dir(): have.setdefault(i.CRC, (zf.read(i), z, i.filename))
        img, missing = b'', []
        for part in rom.iter('part'):
            if part.get('repeat'):
                img += bytes([int(part.text, 16)]) * int(part.get('repeat'), 0)
                continue
            got = have.get(int(part.get('crc'), 16))
            if not got: missing.append(f"{part.get('name')} {part.get('crc')}"); continue
            assert zlib.crc32(got[0]) == int(part.get('crc'), 16)
            img += got[0]
        if missing:
            print(f'{name}: MISSING {", ".join(missing)}'); bad += 1; continue
        if len(img) != 0x4800:
            print(f'{name}: image is {len(img):#x} bytes, not 0x4800'); bad += 1; continue
        open(os.path.join(out, name + '.bin'), 'wb').write(img)
        print(f'{name}: ok, mod {mod}, crc {zlib.crc32(img):08x}')
    sys.exit(bad and 1)


main()
