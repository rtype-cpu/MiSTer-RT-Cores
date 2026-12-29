# part.py a b: first frame where the bitmaps differ and first difference in the sound writes
import sys,numpy as np
H=lambda p:np.fromfile(p+'/run.pix',np.uint8)
a,b=sys.argv[1:3]; A,B=H(a),H(b); print(A.size,B.size)
f=A.size//179 if A.size%179==0 else None
if f and A.size==B.size:
    d=(A.reshape(179,f)!=B.reshape(179,f)).sum(1); print('equal screens',(d==0).sum(),'of 179; first different',np.flatnonzero(d)[:5]+1,d[d>0][:5])
for k in 'vs':
    pass
def W(p): return [l.split() for l in open(p+'/writes.log')]
x,y=W(a),W(b); 
for c in sorted({t[1] for t in x}):
    u=[t for t in x if t[1]==c]; v=[t for t in y if t[1]==c]
    i=next((i for i,(p,q) in enumerate(zip(u,v)) if p[2:]!=q[2:]),min(len(u),len(v))); print(c,len(u),len(v),'equal up to',i,u[min(i,len(u)-1)][0])
