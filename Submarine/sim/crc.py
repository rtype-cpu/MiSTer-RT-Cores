"""crc.py dir : crc32 of the MAME picture of every frame, for cmp= of tb"""
import sys,zlib,numpy as np
d=sys.argv[1];ix=[int(x) for x in open(f'{d}/m.idx') if x.strip()];m=np.memmap(f'{d}/m.raw',np.uint32,'r').reshape(-1,224*256)
c={}
for i in ix:
    if i not in c: c[i]=zlib.crc32((m[i]&0xffffff).tobytes())
print(*('%08x'%c[i] for i in ix),sep='\n')
