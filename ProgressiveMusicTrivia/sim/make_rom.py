#!/usr/bin/env python3
"""make_rom.py <zip> <out> [set]: puts the ROMs in the order of the .mra"""
import sys, zipfile
Z = [zipfile.ZipFile(f) for f in sys.argv[1].split(',')]; s = sys.argv[3] if len(sys.argv) > 3 else 'promutrv'
by = {i.CRC: z.read(i) for z in Z for i in z.infolist()}
Q = {'promutrv': 'dbf03e62 77f09aab b5595f81 a8cf603b bb28fa92 975d48f4 c437f9a8 9e20614d',
     'promutrva': 'dbf03e62 77f09aab 4252bc23 272aba66 44673138 3d35a612 397b9c47 a8cf603b',
     'promutrvb': 'dbf03e62 77f09aab 4252bc23 272aba66 44673138 3d35a612 a8cf603b 2747fd74',
     'promutrvc': 'bb28fa92 4d0107d7 19153d1a cbfa6491 44673138 3d35a612 1a2322be 2747fd74',
     'strvmstr': '9c68b277 3678fb79 16cba1b7 e2954db6 b5595f81 50310557 427eada9 a8cf603b'}
P = {'strvmstr': ' ae734db9 e69da710 d927a1f1 51719714 cfc1a1d1 69ebc0b8 305271cf'}                 # as dumped, for the comparison with MAME
Q['strvmstr2'], P['strvmstr2'] = Q['strvmstr'], P['strvmstr'].replace('305271cf', '749da5a8')      # with ic63.prm of Progressive Music Trivia
b = b''.join(by[int(c, 16)] for c in (Q[s] + P.get(s, ' e37d48be 8d543ea4 6d6e1f68 f2efe300 ee89d24e 1cf9c914 749da5a8')).split())
assert len(b) == 0x4C200; open(sys.argv[2], 'wb').write(b)
