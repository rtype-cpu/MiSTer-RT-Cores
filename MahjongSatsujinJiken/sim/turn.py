#!/usr/bin/env python3
"""turn.py: the picture signal against the frame buffer, and turned pictures against the plain ones (runs h?_ref, _n, _o, _d)"""
import numpy as np
for g,L in (('hm',224),('ht',240)):
    P={}
    for k in ('ref','n','o','d'):
        p=f'out/{g}_{k}/t'; i=np.loadtxt(p+'.idx',int,ndmin=2); P[k]=(i[:,0],i[:,1],np.memmap(p+'.raw','<u4','r').reshape(-1,L,512))
    N=min(len(v[0]) for v in P.values())
    def cmp(a,b,turn,name):
        eq=near=other=0; w=[]; col=0
        ia,_,ra=P[a]; ib,_,rb=P[b]
        for f in range(4,N):
            x=ra[ia[f]]; y=rb[ib[f]]; y=y[::-1,::-1] if turn else y
            if (x==y).all(): eq+=1; continue
            hit=False
            for d in (-1,1):
                if 0<=f+d<N:
                    z=rb[ib[f+d]]; z=z[::-1,::-1] if turn else z
                    if (x==z).all(): hit=True
            near+=hit
            if not hit: other+=1; w.append((f,int((x!=y).sum())))
        # shift test: would one dot to a side fit better?
        print(f'{g} {name}: {N-4} pictures, {eq} equal, {near} equal to the one before or after, {other} other {w[:8]} most dots {max([q for _,q in w],default=0)}')
        return [f for f,_ in w]
    bad=cmp('n','ref',0,'signal read before the edge against the frame buffer')
    cmp('o','n',1,'Flip Screen (added), turned back, against plain'); cmp('d','n',1,'Flip Screen by DIP, turned back, against plain')
    i,_,r=P['n']; c=[(r[i[f]][:,0]!=0).any() for f in range(4,N)]; e=[(r[i[f]][:,511]!=0).any() for f in range(4,N)]
    print(f'{g}: first column used in {sum(c)}, last column used in {sum(e)} of {N-4} pictures; every picture 512 x {L} dots')
