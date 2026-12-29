"""rotation.py dirA dirB : is every picture of run B that of run A turned by 180 degrees?"""
import sys,numpy as np,os
def pics(d):
    n=os.path.getsize(f'{d}/t.raw')//(256*224*4); return [int(x) for x in open(f'{d}/t.idx') if x.strip()],np.memmap(f'{d}/t.raw',np.uint32,'r',shape=(n,224,256))
(ia,a),(ib,b)=pics(sys.argv[1]),pics(sys.argv[2]); N=min(sum(i<len(a) for i in ia),sum(i<len(b) for i in ib))
bad=[]; c={}
for f in range(N):
    k=(ia[f],ib[f])
    if k not in c: c[k]=int(((a[k[0]]^b[k[1]][::-1,::-1])&0xffffff!=0).sum())
    if c[k]: bad.append((f,c[k]))
print(N,'frames, exact 180 degree turn:',N-len(bad),'others:',bad[:25],bad[-12:])
