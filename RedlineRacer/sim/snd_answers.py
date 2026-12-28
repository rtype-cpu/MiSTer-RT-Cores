import gzip,glob,bisect
def rd(p):
    m=[];r=[]
    for l in gzip.open(p,'rt'):
        t=l.split()
        if t[0]=='m' and t[2] in('f0','f2','f4'): m.append((int(t[1]),t[2],int(t[3],16)))
        if t[0]=='p' and t[2]=='1080': r.append((int(t[1]),int(t[3],16)&int(t[4],16)&255))
    return m,r
m,rm=rd(glob.glob('s345/**/m/log.txt.gz',recursive=True)[0])
C=14.31818
req=[];o=0
for t,p,v in m:
    if p=='f0':
        if v&0x20 and not o&0x20: req.append((t,1))
        if o&0x20 and not v&0x20: req.append((t,0))
        o=v
print('F0 INT0 edges',len(req))
ups=[t for t,u in req if u]
import numpy as np
g=np.diff(ups)/C; print('gap between requests us pct',np.percentile(g,[0,1,5,25,50]))
for n in('t1','t0'):
    _,ro=rd(glob.glob('s345/**/%s/snd.txt.gz'%n,recursive=True)[0])
    for nm,r in(('MAME',rm),(n,ro)):
        T=[x for x,_ in r]; lat=[]; none=0;miss=[]
        for i,u in enumerate(ups):
            j=bisect.bisect(T,u); e=ups[i+1] if i+1<len(ups) else 1<<60
            if j<len(T) and T[j]<e: lat.append((T[j]-u)/C)
            else: none+=1; miss.append(u)
        print(nm,'answers',len(r),'requests',len(ups),'without answer before next',none,'first at',[round(x/C/1e6,2) for x in miss[:4]],'latency us',np.percentile(lat,[5,50,95,99.9,100]).round(1))
_,a=rd(glob.glob('s345/**/m/log.txt.gz',recursive=True)[0]);
for n in('t0','t1'):
    _,b=rd(glob.glob('s345/**/%s/snd.txt.gz'%n,recursive=True)[0])
    A=[v&0x80 for _,v in a if 1][2:]; B=[v&0x80 for _,v in b][1:]
    k=next((i for i in range(min(len(A),len(B))) if A[i]!=B[i]),min(len(A),len(B)))
    A2=[v for _,v in a][2:];B2=[v for _,v in b][1:]; k2=next((i for i in range(min(len(A2),len(B2))) if A2[i]!=B2[i]),min(len(A2),len(B2)))
    print(n,'bit7 equal',k,'values equal',k2,'of',len(A),len(B), A2[k2-2:k2+4],B2[k2-2:k2+4], 'last times',a[-1][0]/C/1e6,b[-1][0]/C/1e6)
