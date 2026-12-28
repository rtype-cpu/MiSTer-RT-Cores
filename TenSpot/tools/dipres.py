"""dipres.py : what each switch did in the core's own runs, against the run with the default switches (out/dip_g_b/k.dat, 2304 bytes a picture: 1024 work RAM, 1024 characters, 256 objects)"""
import numpy as np,os
W={0:'port 7000 bit 0',1:'port 7000 bit 1',2:'port 7000 bit 2',6:'coins (bit 6)',7:'coin slot 2 (bit 7)'}
N=['Survival','Moon Cresta','Space Cruiser','Mission Rescue','Uniwars','Batman Part 2','Defend UFO','King and Balloon','Omega','Battle of Atlantis']
L=lambda f:np.fromfile(f,np.uint8).reshape(-1,2304)
def ch(a): return ''.join(chr(48+c) if c<10 else ' ' if c in(10,16,64) else chr(65+c-17) if 17<=c<43 else '.' for c in a)
for g in range(10):
    b=f'out/dip_{g}_base/k.dat'
    if not os.path.exists(b): continue
    B=L(b)
    for k,w in W.items():
        f=f'out/dip_{g}_{k}/k.dat'
        if not os.path.exists(f): print(N[g],w,'missing'); continue
        A=L(f); n=min(len(A),len(B)); A,C=A[:n].copy(),B[:n].copy(); A[:,0x3c0:0x400]=0; C[:,0x3c0:0x400]=0
        r=(A[:,:1024]!=C[:,:1024]).any(1); v=(A[:,1024:2048]!=C[:,1024:2048]).any(1); d=np.nonzero(v)[0]
        o=''
        if len(d):
            i=d[0]; j=min(n-1,i+3); q=np.nonzero(A[j,1024:2048]!=C[j,1024:2048])[0]; o=' characters '+' '.join('%02x:%02x>%02x'%(z,C[j,1024+z],A[j,1024+z]) for z in q[:6])
        rr=np.nonzero(r)[0]; print(f"{N[g]:18s} {w:20s} work RAM different from picture {rr[0] if len(rr) else '-'} ({r.sum()} pictures), screen from picture {d[0] if len(d) else '-'} ({v.sum()}){o}")
