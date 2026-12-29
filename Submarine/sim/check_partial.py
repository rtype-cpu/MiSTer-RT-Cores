"""check_partial.py dir... : like compare.py, for a simulation that is still running (pictures as a sequence)"""
import sys,numpy as np,os
S=256*224
def load(p): n=os.path.getsize(p)//(S*4); return np.memmap(p,np.uint32,'r',shape=(n,224,256))
for n in sys.argv[1:]:
    m=load(f'out/{n}/m.raw');t=load(f'out/{n}/t.raw'); hs={hash((m[i]&0xffffff).tobytes()):i for i in range(min(len(m),len(t)+60))}
    r=[hs.get(hash((x&0xffffff).tobytes()),-1) for x in t]
    L=0x8a0;a=open(f'out/{n}/m.ram','rb').read(L*9000);b=open(f'out/{n}/t.ram','rb').read();N=len(b)//L
    bad=[f for f in range(N) if a[f*L:f*L+L]!=b[f*L:f*L+L]]
    print(n,'pictures',len(t),'not in MAME',r.count(-1),[i for i,x in enumerate(r) if x<0][:40],'frames',N,'RAM differs',len(bad),bad[-12:])
