import sys, numpy as np
l=lambda p:np.fromfile(p+'.ram','u1').reshape(-1,0x1800)
c,m=l(sys.argv[1]),l(sys.argv[2]); n=min(len(c),len(m)); a,b=int(sys.argv[3]),int(sys.argv[4])
for f in range(a,b):
    d=np.nonzero(c[f]!=m[f])[0]; print(f,len(d),[f'{x:04x}:{c[f,x]:02x}/{m[f,x]:02x}' for x in d[:14]], 'core same as MAME frame', [k for k in range(-2,3) if (c[f,:0x100]==m[f+k,:0x100]).all()])
