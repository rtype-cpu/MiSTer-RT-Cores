"""pausecheck.py : a pause of 61 pictures at 300; afterwards everything must go on as in the run without pause (demo runs)"""
import numpy as np
N=0x880+0x100+0x2000
for a,b in (('lf_pause','lfdemo'),('tm_pause','tmdemo')):
    x,y=[np.memmap(f'out/{k}/t.ram',np.uint8,'r').reshape(-1,N)[:,0x80:] for k in(a,b)]
    p=[int((x[i]!=x[302]).sum()) for i in range(303,361)]; q=[int((np.delete(x[i],range(0x980-0x80,0x980+0x880-0x80))!=np.delete(y[i-61],range(0x980-0x80,0x980+0x880-0x80))).sum()) for i in range(365,len(x))]
    print(a,'bytes that change in the pause',max(p),'; after it',len(q),'pictures, equal',q.count(0),'most bytes different',max(q))
