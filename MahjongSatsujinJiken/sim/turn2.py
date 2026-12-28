#!/usr/bin/env python3
"""turn2.py: every differing dot explained? A dot that changed while the picture was drawn has the value of the picture before or after.
For the DIP flip: the shift that fits best."""
import numpy as np, collections
for g,L in (('hm',224),('ht',240)):
    P={}
    for k in ('ref','n','o','d'):
        p=f'out/{g}_{k}/t'; i=np.loadtxt(p+'.idx',int,ndmin=2); P[k]=(i[:,0],np.memmap(p+'.raw','<u4','r').reshape(-1,L,512))
    N=min(len(v[0]) for v in P.values()); pic=lambda k,f:P[k][1][P[k][0][min(max(f,0),N-1)]]
    for a,b,t,n in (('n','ref',0,'signal against frame buffer'),('o','n',1,'Flip Screen (added)')):
        bad=[]; tot=0; frames=0
        for f in range(4,N):
            x=pic(a,f); T=(lambda z:z[::-1,::-1]) if t else (lambda z:z)
            m=x!=T(pic(b,f))
            if not m.any(): continue
            frames+=1; tot+=int(m.sum())
            for d in (-2,-1,1,2): m&=x!=T(pic(b,f+d))
            if m.any(): bad.append((f,int(m.sum())))
        print(g,n,': pictures with a difference',frames,'dots',tot,'; dots that are in no picture up to 2 before or after:',sum(q for _,q in bad),'in',len(bad),'pictures',bad[:12])
    c=collections.Counter(); rest=[]
    for f in range(4,N,25):
        x=pic('d',f)[::-1,::-1].astype(np.int64); y=pic('n',f).astype(np.int64); r=[]
        for dy in range(-17,18):
            for dx in range(-8,9):
                u=x[max(0,dy):L+min(0,dy),max(0,dx):512+min(0,dx)]; v=y[max(0,-dy):L+min(0,-dy),max(0,-dx):512+min(0,-dx)]; r.append((float((u!=v).mean()),abs(dy)+abs(dx),dx,dy))
        q=min(r); c[q[2],q[3]]+=1; rest.append((f,q[2],q[3],round(q[0]*100,2)))
    print(g,'DIP flip, best shift (dots along a line, lines) and pictures:',dict(c)); print(rest[::3])
