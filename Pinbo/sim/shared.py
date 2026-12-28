import sys, numpy as np
l=lambda p:np.fromfile(p+'.ram','u1').reshape(-1,0x1800)
c,m=l(sys.argv[1]),l(sys.argv[2]); n=min(len(c),len(m)); d=c[:n,0x1000:0x1800]!=m[:n,0x1000:0x1800]; s=d.sum(0)
r=[]; 
for a in np.nonzero(s)[0]:
    if r and a-r[-1][1]<=2: r[-1][1]=a; r[-1][2]+=s[a]
    else: r.append([a,a,s[a]])
print([f'{a:03x}-{b:03x}:{k}' for a,b,k in r][:60]); print(d.sum(1))
w=[i for i in range(n) if d[i].sum()>20]; print(w)
for f in (20,100,190): 
    a=np.nonzero(d[f])[0][:12]; print(f,[(hex(x),hex(c[f,0x1000+x]),hex(m[f,0x1000+x])) for x in a])
