import numpy as np
import os
O=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','out','')
P=[0,4,0x20,0x24,0x40,0x44,0x60,0x64]
pal=np.array([(p>>2&1)*4|(p>>5&1)*2|(p>>6&1) for p in P])
def vram(n): return np.fromfile(O+n+'.vram',np.uint8).reshape(-1,3,8192)
def col(f): b=np.unpackbits(f,axis=1).reshape(3,256,256); return pal[b[0]*4+b[1]*2+b[2]]
for n,k in (('v50',270),('v55',290),('v60',310),('vfl',270),('f55',290)):
    v=np.fromfile(O+n+'.vid',np.uint8); V=v[-65536:].reshape(256,256); 
    if n in('v60','vfl'): V=V[::-1,::-1]
    a=vram(n); print(n,'pixels out',len(v)/65536,'pins vs memory, wrong pixels:',[(int(k+d),int((V!=col(a[k+d])).sum())) for d in (-1,0,1)])
a,b=vram('full'),vram('s_p1_1');n=min(len(a),len(b));print('full clock vs fast clock',sum((a[i]==b[i]).all() for i in range(n)),n)
r=np.fromfile(O+'hold.ram',np.uint8).reshape(-1,1024);last=None
for i in range(len(r)):
    c=int(r[i][0x3ec])*256+int(r[i][0x3ed])
    if c!=last: print('hold frame',i,'credit units',c); last=c
for n in ('v50','v55','v60','f55'):
    r=np.fromfile(O+n+'.ram',np.uint8).reshape(-1,1024); ay=open(O+n+'.ay').readlines(); print(n,'first sounds at s',[round(int(l.split()[3])/20.79e6,3) for l in ay[1:200:60]])
