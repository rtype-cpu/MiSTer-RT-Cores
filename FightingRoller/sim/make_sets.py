#!/usr/bin/env python3
"""make_sets.py <folder with zips> <output folder> [keep] [shift [nops]]

Writes for every version  zips/<set>.zip  for MAME and  img/<set>.bin  for the simulation.
Unless "keep" is given these are test copies in which LD A,R reads a constant (ED 5F
becomes 3E 0E), so that random numbers can't make whole games drift apart, and in which
the loop of the sound program waits for the sound interrupt (HALT) before each round.
As it is, that loop runs beside the interrupt, and a few microseconds decide whether a note
starts one interrupt earlier or later. MAME differs from itself in the same way when the
sound program starts one NOP later. With the HALT it always repeats exactly.
"shift" lets the main program start 10 cycles (3 microseconds) later. MAME then differs from
itself at the few moments where the program's work ends just as the picture interrupt comes."""
import glob, os, sys, zipfile
here = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, os.path.join(here, '../mra'))
from make_mra import GAMES, SIZE, parts
from roms import ROMS
src, out = sys.argv[1:3]; keep, shift = 'keep' in sys.argv, 'shift' in sys.argv
byc = {i.CRC: zipfile.ZipFile(z).read(i) for z in glob.glob(src + '/*.zip') for i in zipfile.ZipFile(z).infolist() if i.file_size}
for d in ('zips', 'img'): os.makedirs(f'{out}/{d}', exist_ok=True)
for g in GAMES:
    name = g[1]; sound = {r[3] for r in ROMS[name]['audiocpu']}; main = {r[3] for r in ROMS[name]['maincpu']}
    def get(crc):
        b = byc[int(crc, 16)]
        if keep: return b
        if crc in sound:
            assert b[0x1f8:0x1fb] == b'\x3a\x00\x20' and not any(b[0x40:0x60])
            return b[:0x40] + b'\x76\x3a\x00\x20\xc9' + b[0x45:0x1f8] + b'\xcd\x40\x00' + b[0x1fb:]
        if crc in main: b = b.replace(b'\xed\x5f', b'\x3e\x0e')
        if shift and b[:6] == b'\xf3\xaf\x32\x01\xfc\xc3':     # the first JP by way of unused bytes, same checksum
            n = int(sys.argv[sys.argv.index('shift') + 1]) if sys.argv[-1].isdigit() else 0
            c = bytearray(b); c[5:8] = b'\xc3\x0a\x00'; c[10:16] = (bytes(n) + b[5:8]).ljust(6, b'\0'); c[0x1d] = (c[0x1d] + sum(b) - sum(c)) & 255; b = bytes(c)
        return b
    n = sum(byc[int(c, 16)].count(b'\xed\x5f') for c in main)
    img = b''.join(bytes(p) if isinstance(p, int) else get(p[1]) for p in parts(name)); assert len(img) == SIZE
    open(f'{out}/img/{name}.bin', 'wb').write(img)
    with zipfile.ZipFile(f'{out}/zips/{name}.zip', 'w') as z:
        for f, crc in {r[0]: r[3] for t in ROMS[name].values() for r in t}.items(): z.writestr(f, get(crc))
    print(name, n, 'places with LD A,R')
