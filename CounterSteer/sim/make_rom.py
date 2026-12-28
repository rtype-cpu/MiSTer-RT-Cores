#!/usr/bin/env python3
"""make_rom.py cntsteer.zip rom.bin : the ROM image that the .mra puts together"""
import sys, zipfile
z = zipfile.ZipFile(sys.argv[1]); by = {i.CRC: z.read(i) for i in z.infolist()}
P = (0xb6fdd7fd, 0x932423a5, 0x278e7fed, 0x00624e34, 0x9227a9ce, 0x740e4896, 0x273eddae, 0x8321e332, 0xa24bcfef, 0x592481a7, 0x9366e9d5, 0xd9537d33, 0x4f4e9d6f,
     0xd38e94fd, 0xb0c9de83, 0x8aff285f, 0x7eff6d02, 0x4db6c146, 0xadede1e6, 0x1e9ce047, 0xe2198c9e, 0x08dfd511, 0x8676ad80, 0x10e2cab4)
d = b''.join(by[c] for c in P); assert len(d) == 0x48300, hex(len(d))
open(sys.argv[2], 'wb').write(d)
