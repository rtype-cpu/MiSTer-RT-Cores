#!/usr/bin/env python3
"""norandom.py zips images out [b]: test copies in which LD A,R reads a constant.

The program takes random numbers from the processor's R register, which counts
instructions, so whole games drift apart after some seconds unless both sides are
cycle for cycle the same. The program adds up its ROM, so the sums stay as they are:
ED 5F becomes 3E 0E. With b the skiers come from the other half of the numbers.
Writes out/zips/<set>.zip for MAME and out/img/<set>.bin for the simulation."""
import glob, os, sys, zipfile, xml.etree.ElementTree as ET
here = os.path.dirname(os.path.abspath(__file__)); zips, imgs, out = sys.argv[1:4]
def fix(b):
    if len(sys.argv) > 4: b = b.replace(b'\xed\x5f\xfe\x50', b'\x3e\x5e\xfe\x00')
    return b.replace(b'\xed\x5f', b'\x3e\x0e')
byc = {i.CRC: zipfile.ZipFile(z).read(i) for z in glob.glob(zips + '/*.zip') for i in zipfile.ZipFile(z).infolist() if i.file_size}
os.makedirs(out + '/zips', exist_ok=True); os.makedirs(out + '/img', exist_ok=True)
for m in glob.glob(os.path.join(here, '../releases/*.mra')):
    r = ET.parse(m).getroot(); name = r.findtext('setname'); at = 0
    img = open(f'{imgs}/{name}.bin', 'rb').read(); new = b''
    with zipfile.ZipFile(f'{out}/zips/{name}.zip', 'w') as z:
        for p in r.find("rom[@index='0']"):
            if p.get('repeat'): b = bytes(int(p.get('repeat'), 0))
            else:
                b = byc[int(p.get('crc'), 16)]
                if at < 0x8000: b = fix(b)
                try: z.getinfo(os.path.basename(p.get('name')))
                except KeyError: z.writestr(os.path.basename(p.get('name')), b)
            new += b; at += len(b)
    assert len(new) == len(img)
    open(f'{out}/img/{name}.bin', 'wb').write(new)
    print(name, sum(new[i:i+2] != img[i:i+2] and new[i] == 0x3E for i in range(0x8000)), 'places')
