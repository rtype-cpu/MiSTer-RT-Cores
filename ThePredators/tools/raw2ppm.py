import sys
for f in sys.argv[1:]:
    d=open(f,'rb').read(); r=bytearray(len(d)//4*3); r[0::3]=d[2::4]; r[1::3]=d[1::4]; r[2::3]=d[0::4]
    open(f[:-4]+'.ppm','wb').write(b'P6\n388 232\n255\n'+bytes(r))
