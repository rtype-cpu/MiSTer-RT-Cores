import numpy as np
R=0xA10+0x2000
for k,(n,exp) in {0:("en0",180),1:("en1",150),2:("en2",90),3:("en3",120)}.items():
    o=[]
    for s in "tm":
        r=np.memmap(f"out/{n}/{s}.ram",np.uint8,"r").reshape(-1,R)[:,0xA10:]; w=lambda a:(r[:,a].astype(int)|r[:,a+1].astype(int)<<8)
        g,u=w(0xaa2),w(0xaa0); d=np.diff(g); f=[int(x)+1 for x in np.flatnonzero((d>20)&(d<1000))]
        o.append([(x,int(g[x]-g[x-1])+min(10,int(g[x-1]+w(0xab1)[x])),int(u[x-1]),int(u[min(x+25,len(u)-1)])) for x in f]); e=(w(0xaa0),g)
        if s=="t": T=e
    m=min(len(T[0]),len(e[0])); print(f"value {k}: stored {w(0xab1)[800]}, pickups (frame, added, energy used before, 25 frames later) core {o[0]} MAME {o[1]}; both energy counters equal in {int(((T[0][:m]==e[0][:m])&(T[1][:m]==e[1][:m])).sum())} of {m} frames")
