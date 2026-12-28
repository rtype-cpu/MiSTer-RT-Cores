import sys
def rd(n,k,z):
    f=open(n+k,'rb');o=[]
    while True:
        b=f.read(z)
        if len(b)<z:return o
        o.append(b)
m,s=sys.argv[1:3]
out=[]
import os
for k,z in (('.vram',24576),('.ram',1024)):
    a=rd(m,k,z);b=rd(s,k,z)[1:];n=min(len(a),len(b))
    d=[sum(x!=y for x,y in zip(a[i],b[i])) if a[i]!=b[i] else 0 for i in range(n)]
    bad=[i for i in range(n) if d[i]]
    out.append('%s %d/%d equal, worst %d bytes, first %s'%(k,n-len(bad),n,max(d+[0]),[(i,d[i]) for i in bad[:4]]))
def ay(n): return [tuple(l.split()[1:3]) for l in open(n+'.ay')]
a,b=ay(m),ay(s);n=min(len(a),len(b));fd=next((i for i in range(n) if a[i]!=b[i]),None)
out.append('ay %d vs %d writes, first difference %s'%(len(a),len(b),fd))
print('\n   '.join(out))
