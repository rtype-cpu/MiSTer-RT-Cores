"""times of the first register write after each picture mark, MAME against core: nmid.py m.log c.log [pictures]"""
import sys,collections
def rd(f):
    r=[];w=0
    for l in open(f):
        p=l.split()
        if len(p)<3: continue
        if p[1]=='f': w=1; t=int(p[0])
        elif p[1]=='w' and w: r.append((t,int(p[0]),p[2],p[3])); w=0
    return r
a,b=rd(sys.argv[1]),rd(sys.argv[2]); n=int(sys.argv[3]) if len(sys.argv)>3 else 700
print(collections.Counter(y[1]-x[1] for x,y in zip(a[:n],b)),collections.Counter(y[0]-x[0] for x,y in zip(a[:n],b)))
for i in range(12): print(a[i],b[i], a[i][1]-a[i][0], b[i][1]-b[i][0])
