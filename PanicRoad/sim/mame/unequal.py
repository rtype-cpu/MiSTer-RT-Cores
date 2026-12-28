"""unequal.py run [until] : the cause of every unequal picture of core (t) and MAME (m). For each: which memory the picture is made of differs
(sprites 2000-3cff, text c000-cfff), and if each place that differs has the value of the other machine at most 3 pictures earlier or later."""
import sys,os,collections,numpy as np
p='out/'+sys.argv[1]; H=224*256; M=os.environ.get("M",p+"/m"); names=(p+"/t",M)     # M=other recording of MAME; S=file for the state of each picture
raw=[np.memmap(k+'.raw','<u4','r') for k in names]; raw=[r[:len(r)//H*H].reshape(-1,H) for r in raw]; idx=[[int(x) for x in open(k+'.idx').read().split()] for k in names]
ram=[np.memmap(k+'.ram',np.uint8,'r').reshape(-1,0x5000) for k in names]; n=min(len(idx[0]),len(idx[1])); n=min(n,int(sys.argv[2])) if len(sys.argv)>2 else n
sel=np.zeros(0x5000,bool); 
for i in range(0x2000,0x3d00,0x20): sel[i:i+4]=1
sel[0x4000:]=1; sel[0x4001::4]=0; sel[0x4003::4]=0
st=np.zeros(n,np.uint8); st[:2]=2; W=3; C=collections.Counter(); left=[]; run=0; runs=[]
for f in range(2,n):
    a,b=raw[0][idx[0][f]]&0xffffff,raw[1][idx[1][f]]&0xffffff
    if (a==b).all():
        if run: runs.append(run); run=0
        C['equal']+=1; st[f]=2; continue
    run+=1; C['unequal']+=1; ok=False
    # the picture f is made of the memory at the start of the blanking before (f-1) or of f
    for g in (f-1,f):
        d=np.flatnonzero((ram[0][g]!=ram[1][g])&sel)
        if len(d)==0: continue
        lo,hi=max(0,g-W),min(n-1,g+W)+1
        t=all((ram[1][lo:hi,x]==ram[0][g,x]).any() or (ram[0][lo:hi,x]==ram[1][g,x]).any() for x in d)
        kind=('text' if (d>=0x4000).any() else '')+(' sprites' if (d<0x4000).any() else '')
        ok=True; C[kind.strip()+(', only earlier or later' if t else ', other values')]+=1
        if t: st[f]=1
        else: left.append((f,int((a!=b).sum())))
        break
    if not ok: C['memory equal']+=1; left.append((f,int((a!=b).sum())))
if run: runs.append(run)
print(sys.argv[1],dict(C),'longest row of unequal pictures',max(runs,default=0),'| not explained',len(left),left[:12])
if os.environ.get("S"): np.save(os.environ["S"],st)
