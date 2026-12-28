import numpy as np
L=lambda n:(np.memmap(f"out/{n}/t.raw","<u4","r").reshape(-1,224,256),np.loadtxt(f"out/{n}/t.idx",int))
(a,i),(b,j)=L("cnof"),L("cturn"); n=min(len(i),len(j)); bad=[(k,int((a[i[k]]!=b[j[k]][::-1,::-1]).sum())) for k in range(1,n) if (a[i[k]]!=b[j[k]][::-1,::-1]).any()]
print(f"flip: {n-1} pictures, {n-1-len(bad)} exact half turns, others {bad}")
