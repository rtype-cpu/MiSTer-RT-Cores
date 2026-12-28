#!/usr/bin/env python3
"""make_sets.py <folder with zips> <output folder> [keep]

Writes for every version  zips/<set>.zip  for MAME and  img/<set>.bin  for the simulation.
Unless "keep" is given these are test copies in which LD A,R of the main program reads a
constant (ED 5F becomes 3E 0E): the program takes random numbers from the Z80's R register,
and whole games would drift apart unless both sides are equal to the clock."""
import glob, os, sys, zipfile, zlib
here = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, os.path.join(here, '../mra'))
from roms import ROMS
src, out = sys.argv[1:3]; keep = 'keep' in sys.argv
byc = {i.CRC: zipfile.ZipFile(z).read(i) for z in glob.glob(src + '/*.zip') for i in zipfile.ZipFile(z).infolist() if i.file_size}
for d in ('zips', 'img'): os.makedirs(f'{out}/{d}', exist_ok=True)
for name, roms in ROMS.items():
    img, n = bytearray(0x14040), 0
    with zipfile.ZipFile(f'{out}/zips/{name}.zip', 'w') as z:
        for at, size, f, crc in roms:
            b = byc[int(crc, 16)]; assert len(b) == size and zlib.crc32(b) == int(crc, 16)
            if at < 0x4000:
                n += b.count(b'\xed\x5f')
                if not keep: b = b.replace(b'\xed\x5f', b'\x3e\x0e')
            img[at:at + size] = b; z.writestr(f, b)
    open(f'{out}/img/{name}.bin', 'wb').write(img)
    print(name, n, 'places with LD A,R')
