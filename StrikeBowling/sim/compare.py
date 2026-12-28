#!/usr/bin/env python3
"""Compares a run of tb (mame=1 log=<prefix>.log) with one of mame_capture.lua.

    compare.py <tb prefix> <mame prefix> [side by side picture prefix]

Writes: are they the same in order, address and value, and how far apart in CPU clocks?
Pictures: "equal", "mid-picture" (every dot is that of this MAME picture or of the one before or
after: the program drew while the picture was shown) or "other". The pictures of tb are those of
raw=1 or PPM files. turn=1 compares the pictures that the game turns for player 2 with upright ones of MAME (NOFLIP=1).
With freeze=1 tb draws as MAME does, at the end, and all should be equal.
"""
import sys, os, glob, collections
import numpy as np
turn='turn=1' in sys.argv; sys.argv=[x for x in sys.argv if x!='turn=1']
a,b=sys.argv[1:3]
def log(f):
    r=[]
    for l in open(f+'.log'):
        c=l.split()
        if len(c)>=3: r.append((int(c[0]),c[1],c[2]))
    return r
A,B=log(a),log(b); end=min(A[-1][0],B[-1][0])-200
A=[x for x in A if x[0]<end]; B=[x for x in B if x[0]<end]
def seq(name,la,lb):
    n=min(len(la),len(lb)); first=next((i for i in range(n) if la[i][1:]!=lb[i][1:]),None)
    m=n if first is None else first
    d=collections.Counter(abs(x[0]-y[0]) for x,y in zip(la[:m],lb[:m])); far=max(d) if d else 0
    print(f'  {name}: core {len(la)} MAME {len(lb)}, equal in order and value: '+('ALL' if first is None and len(la)==len(lb) else str(m))+f'; within 20 clocks {100*sum(v for k,v in d.items() if k<=20)/max(m,1):.2f} %, farthest {far}')
    if first is not None: print('    first difference: core',la[first-1:first+3],'MAME',lb[first-1:first+3])
print(f'{a}: {end/1996800:.1f} s')
sel=lambda l,f:[x for x in l if f(x[1])]
seq('ball select port 4',sel(A,lambda q:q=='0004'),sel(B,lambda q:q=='0004'))
seq('screen memory and shifter',sel(A,lambda q:q[0] in'89ab' or q in('0001','0002')),sel(B,lambda q:q[0] in'89ab' or q in('0001','0002')))
seq('sound chip',sel(A,lambda q:q[0]=='f'),sel(B,lambda q:q[0]=='f'))
seq('ports 3 and 5',sel(A,lambda q:q in('0003','0005')),sel(B,lambda q:q in('0003','0005')))
def pics(p):
    if not os.path.exists(p+'.raw'):
        r={}
        for f in glob.glob(glob.escape(p)+'_[0-9]*.ppm'):
            d=open(f,'rb').read(); r[int(f[-9:-4])]=np.frombuffer(d,np.uint8,offset=len(d)-224*240*3).reshape(224,240,3)
        return r,{f:f for f in r}
    r=np.memmap(p+'.raw',np.uint8,'r'); ix=[int(x) for x in open(p+'.idx')]
    w=len(r)//(max(ix)+1)//(224*3); r=r.reshape(-1,224,w,3)
    if w==256: r=r[:,:,8:248]
    return r,ix
pa,ia=pics(a); pb,ib=pics(b); frames=sorted(ia) if isinstance(ia,dict) else range(1,min(len(ia),len(ib))-1); eq=mid=0; bad=[]; cache={}; n=0; turned=set(); up=0
off=int(sys.argv[4]) if len(sys.argv)>4 else 0
for f in frames:
    if not 1<=f+off<len(ib): continue
    n+=1
    k=(ia[f],ib[f+off],ib[f+off-1],ib[min(f+off+1,len(ib)-1)])
    if k not in cache:
        x,y,z,q=pa[k[0]],pb[k[1]],pb[k[2]],pb[k[3]]
        e=(x==y).all(2)
        if turn and not e.all():        # upside down in the core, upright in MAME
            r=x[::-1,::-1]; g=(r==y).all(2)
            if g.sum()>e.sum(): x,e=r,g; turned.add(k)
        cache[k]=(0,0) if e.all() else (1,0) if (e|(x==z).all(2)|(x==q).all(2)).all() else (2,int((~e).sum()))
    c=cache[k]; up+=k in turned
    if c[0]==0: eq+=1
    elif c[0]==1: mid+=1
    else: bad.append((f,c[1]))
print(f'  pictures {n}: equal {eq}, mid-picture {mid}, other {len(bad)}'+(f'; {up} of them turned by 180 degrees' if turn else ''))
runs=[]
for f,c in bad:
    if runs and runs[-1][1]==f-1: runs[-1][1]=f; runs[-1][2]=max(runs[-1][2],c)
    else: runs.append([f,f,c])
print('   ',' '.join(f'{x}-{y}:{c}' for x,y,c in runs[:20]),'...' if len(runs)>20 else '')
if len(sys.argv)>3 and sys.argv[3]!='-' and bad:
    from PIL import Image
    s=[max((q for q in bad if r[0]<=q[0]<=r[1]),key=lambda t:t[1])[0] for r in sorted(runs,key=lambda r:-r[2])[:4]]
    for f in s:
        x,y=np.array(pa[ia[f]]),np.array(pb[ib[f+off]]); e=np.where((x!=y).any(2)[...,None],255,0).astype(np.uint8).repeat(3,2)
        Image.fromarray(np.hstack([np.rot90(i,-1) for i in (x,y,e)])).save(f'{sys.argv[3]}_{f}.png')
