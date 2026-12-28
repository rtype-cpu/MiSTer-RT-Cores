#!/usr/bin/env python3
"""make_rom.py <folder with the ROM zips> <set> rom.bin : the ROM image that the .mra puts together"""
import sys, zipfile
SETS = {'ladyfrog': (0xfa4466e6, 0xb0932498, [(0x61b3baaa, 0x8a27fc0a), (0x88aaff58, 0xe1a137d3), (0x8c73baa1, 0x7816925f)]),
        'toucheme': (0x26f4580b, 0x902589aa, [(0xd257382f, 0x223b4435), (0xfeb1b974, 0x96dcc2f3), (0xfc6808bf, 0xb8667a6b)])}
SETS['touchemea'] = (0x4e72312d,) + SETS['toucheme'][1:]
n = sys.argv[2]; z = zipfile.ZipFile(f"{sys.argv[1]}/{'ladyfrog' if n == 'ladyfrog' else 'toucheme'}.zip")
by = {i.CRC: z.read(i) for i in z.infolist()}; m, s, g = SETS[n]
d = by[m] + by[s] + b''.join(bytes(x for p in zip(by[a], by[b]) for x in p) for a, b in g)
assert len(d) == 0x78000, hex(len(d)); open(sys.argv[3], 'wb').write(d)
