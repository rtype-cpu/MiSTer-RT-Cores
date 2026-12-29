#!/usr/bin/env python3
"""make_sets.py <folder with zips> <output folder> [keep]

Writes for every version  zips/<set>.zip  for MAME and  img/<set>.bin  for the simulation.
Unless "keep" is given these are test copies in which LD A,R reads a constant (ED 5F
becomes 3E 0E): the programs may take random numbers from the Z80's R register, and then
whole games drift apart unless both sides are equal to the clock."""
import glob, os, sys, zipfile
here = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, os.path.join(here, '../mra'))
from make_mra import GAMES, parts
from roms import ROMS
src, out = sys.argv[1:3]; keep = 'keep' in sys.argv
byc = {i.CRC: zipfile.ZipFile(z).read(i) for z in glob.glob(src + '/*.zip') for i in zipfile.ZipFile(z).infolist() if i.file_size}
OLD = {'tsamuraia': 'tsamurai2', 'ladymstra': 'ladymstr2', 'ringfgta': 'ringfgt2'}        # names before MAME 0.27x
for d in ('zips', 'img'): os.makedirs(f'{out}/{d}', exist_ok=True)
for g in GAMES:
    name, places = g[1], 0
    main = {r[3] for r in ROMS[name]['maincpu'][1]}
    def get(crc):
        global places
        b = byc[int(crc, 16)]
        return b.replace(b'\xed\x5f', b'\x3e\x0e') if crc in main and not keep else b
    n = sum(byc[int(c, 16)].count(b'\xed\x5f') for c in main)
    img = b''.join(bytes(p) if isinstance(p, int) else get(p[1]) for p in parts(name)); assert len(img) == 0x46000
    open(f'{out}/img/{name}.bin', 'wb').write(img)
    for zn in {name, OLD.get(name, name)}:
        with zipfile.ZipFile(f'{out}/zips/{zn}.zip', 'w') as z:
            done = set()
            for r in ROMS[name].values():
                for f, _, _, crc in r[1]:
                    if f not in done: z.writestr(f, get(crc)); done.add(f)
    print(name, n, 'places with LD A,R')
