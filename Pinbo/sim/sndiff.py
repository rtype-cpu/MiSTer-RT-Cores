"""sndiff.py prefix : the sound writes of core and MAME that have no partner, and if they changed anything"""
import sys, difflib
r=lambda p:[l.split()[2:]+[l.split()[0]] for l in open(p+'.log') if ' snd ' in l]
x,y=r(sys.argv[1]+'/t'),r(sys.argv[1]+'/m'); a=[' '.join(v[:2]) for v in x]; b=[' '.join(v[:2]) for v in y]
i=j=0; out=[]
while i<len(a) and j<len(b):
    if a[i]==b[j]: i+=1; j+=1; continue
    best=None                                  # the shortest repair after which 24 writes agree
    for n in range(1,400):
        for k in range(n+1):
            u,v=i+k,j+n-k
            if a[u:u+24]==b[v:v+24] and u<len(a) and v<len(b): best=(k,n-k); break
        if best: break
    if not best: out.append((x[i][2],'no common point any more')); break
    out.append((x[i][2],'core only',a[i:i+best[0]],'MAME only',b[j:j+best[1]])); i+=best[0]; j+=best[1]
print(len(a),'/',len(b),'places',len(out),'left at the end',len(a)-i,len(b)-j)
for o in out[:40]: print(' ',o)
