"""pauses.py with without script : the memory of a run with pauses, the paused pictures left out, against the run without"""
import sys, numpy as np
l=lambda p:np.fromfile(p+'.ram','u1').reshape(-1,0x1800)
a,b=l(sys.argv[1]),l(sys.argv[2]); on=0; ev={}
for x in open(sys.argv[3]):
    f,n,v=x.split()
    if n=='pause': ev[int(f)]=int(v,0)
best=None
for d in (0,1,2):
    keep=[]; on=0
    for f in range(len(a)):
        if f-d in ev: on=ev[f-d]
        if not on: keep.append(f)
    x=a[keep]; n=min(len(x),len(b)); e=int((x[:n]==b[:n]).all(1).sum())
    if best is None or e>best[0]: best=(e,n,d,len(a)-len(keep))
print('%d of %d frames equal in every byte (%d paused frames left out, shift %d)'%(best[0],best[1],best[3],best[2]))
strip=lambda p:[x.split(' ',1)[1] for x in open(p+'.log')]
x,y=strip(sys.argv[1]),strip(sys.argv[2]); n=min(len(x),len(y)); print('writes %d / %d, the first %d %s'%(len(x),len(y),n,'equal in order' if x[:n]==y[:n] else 'NOT equal, from %d'%next(i for i in range(n) if x[i]!=y[i])))
