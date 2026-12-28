#!/usr/bin/env python3
"""scroll.py <folder: ram, log of a run> : which place of the picture shows the piece of road on which the program believes the rider to be?
Uses the turning circuit's formula, the map memory and the program's own look into the course ROM (0406: tile under the rider)."""
import sys,numpy as np
from collections import Counter
D=sys.argv[1]; r=np.fromfile(D+'/ram','u1'); r=r[:len(r)//0x2a00*0x2a00].reshape(-1,0x2a00); regs=[0]*5; R=[]
for l in open(D+'/log'):
    t=l.split()
    if t[1]=='sub': regs[int(t[2],16)&7]=int(t[3],16)
    else: R.append(list(regs))
px,py=np.meshgrid(np.arange(256),np.arange(240)+8); H=np.zeros(px.shape,int); n=0; oct_=Counter(); hist={}
K=Counter()
for f in range(3480,min(len(R),4350)):
    if (r[f,0x400]&0x90)!=0x90 or r[f,0x406]==r[f-1,0x406]: continue        # only when the rider comes to another tile
    q=R[f]; X=q[1]|(q[3]&0xc0)<<2; Y=q[0]|(q[3]&0x30)<<4; t=q[3]&7; s=q[4]
    frc=s if t&1 else -s; a0,b0=(frc,-256) if t&2 else (256,frc); a,b=(-a0,-b0) if t&4 else (a0,b0)
    dx,dy=px-256,py-256; u=((((Y if t&2 else X)<<8)+dx*a-dy*b)>>8)&1023; w=((((X if t&2 else Y)<<8)+dx*b+dy*a)>>8)&1023
    M=r[f,0x1a00:0x2a00].reshape(64,64); e=(M[w>>4,u>>4]==r[f,0x406]); H+=e; n+=1; oct_[t]+=1; hist.setdefault(t,np.zeros(px.shape,int)); hist[t]+=e
i=np.unravel_index(H.argmax(),H.shape); print('moments when the rider comes to another tile:',n,'in the octants',dict(oct_)); print('best place of the picture (column, line)',i[1],i[0]+8,'shows that tile in %d of %d, an average place in %.0f'%(H.max(),n,H.mean()))
for t in sorted(hist): print(' octant',t,'%d of %d'%(hist[t][i],oct_[t]))
