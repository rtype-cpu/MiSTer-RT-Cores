# cmpnv.py <mame nvram> <core nv.bin>: MAME stores the 16-bit words low byte first
import sys
m,c=(open(f,'rb').read() for f in sys.argv[1:3]); m=bytes(m[i^1] for i in range(len(m)))
d=[(hex(i),m[i],c[i]) for i in range(1024) if m[i]!=c[i]]; print(len(d),'different',d[:20])
