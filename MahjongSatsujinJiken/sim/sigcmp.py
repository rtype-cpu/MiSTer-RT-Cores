#!/usr/bin/env python3
"""sigcmp.py REF RUN FROM: pictures from the video output (read just before the clock edge) against the frame buffer.
A dot drawn while the beam passed must be that of a picture up to 2 before or after."""
import sys, numpy as np
def rd(p):
    h=int(open(p+'.dim').read()); return np.loadtxt(p+'.idx',int,ndmin=2)[:,0],np.memmap(p+'.raw','<u4','r').reshape(-1,h,512)
(ia,a),(ib,b)=rd(sys.argv[1]),rd(sys.argv[2]); N=min(len(ia),len(ib)); s=int(sys.argv[3])+2; eq=draw=0; bad=[]; first=last=0
for f in range(s,N-2):
    x=b[ib[f]]; m=x!=a[ia[f]]; first+=(x[:,0]!=0).any(); last+=(x[:,511]!=0).any()
    if not m.any(): eq+=1; continue
    for d in (-2,-1,1,2): m&=x!=a[ia[f+d]]
    if m.any(): bad.append((f,int(m.sum())))
    else: draw+=1
print(f'{sys.argv[2]}: pictures {N-2-s}, equal {eq}, drawn while the beam passed {draw}, other {len(bad)} {bad[:6]}; first column used in {first}, last in {last}')
