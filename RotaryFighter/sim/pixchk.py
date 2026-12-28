import sys
f,rot,pk=sys.argv[1],int(sys.argv[2]),int(sys.argv[3])
import numpy as np
R=4+8192+(1536 if rot else 0)+4
d=np.fromfile(f,np.uint8).reshape(-1,R);VX,VY,X0,Y0=(232,256,8,0) if rot else (256,224,0,32)
p=np.fromfile(f+'.pix',np.uint8).reshape(-1,VY,VX,3)
def ren(n): return np.unpackbits(d[n,4:4+8192],bitorder='little').reshape(256,256)[Y0:Y0+VY,X0:X0+VX]
for i in range(len(p)):
    n=i*pk;r=[int(((p[i,:,:,0]>0)!=ren(n-k)).sum()) for k in range(3) if n>=k]
    if any(r):print(n,r)
