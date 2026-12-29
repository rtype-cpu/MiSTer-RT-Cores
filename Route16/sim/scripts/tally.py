"""Counts of the runs P_, T_, L_: equal bitmaps, screens, writes; RAM without bytes that differ from the first frame on"""
import numpy as np,glob,os,sys
def rec(p,n):
    if not os.path.exists(p): return {}
    a=np.fromfile(p,np.uint8); a=a[:len(a)//n*n].reshape(-1,n); return {int.from_bytes(x[:4].tobytes(),'little'):x[4:] for x in a}
def wr(p):
    r={}
    for l in open(p):
        t=l.split()
        if l.endswith('\n') and len(t)>=3 and t[1]!='p': r.setdefault({'a':'s','d':'s'}.get(t[1],t[1]),[]).append(t[1]+t[2]+(t[3] if t[1] in '' else ''))
    return r
for k in sys.argv[1:] or 'PTL':
    for d in sorted(glob.glob(f'work/so/{k}_*_x')):
        n=os.path.basename(d)[:-2]; m=f'work/mo/{n}'; a,b=rec(m+'/run.ram',0x8406),rec(d+'/run.ram',0x8406); F=sorted(set(a)&set(b))
        if not F: continue
        x,y=[np.array([z[f] for f in F]) for z in (a,b)]; D=x[:,:0x400]!=y[:,:0x400]; ram=(~D.any(1)).sum(); bm=[(x[:,i:i+0x4000]==y[:,i:i+0x4000]).all(1) for i in (0x400,0x4400)]
        la=((x[:,0x8400:]&63)==(y[:,0x8400:]&63)).all(1)
        p,q=rec(m+'/run.pix',245764),rec(d+'/run.pix',245764); G=sorted(set(p)&set(q)); sc=sum((p[g].reshape(240,256,4)[:,:,:3]==q[g].reshape(240,256,4)[::-1,::-1,:3]).all() for g in G)
        A,B=wr(m+'/writes.log'),wr(d+'/writes.log'); w=[]
        for c in sorted(A):
            u,v=A[c],B.get(c,[]); l=min(len(u),len(v)); i=next((i for i in range(l) if u[i]!=v[i]),l); w.append(f'{c}:{i}/{len(u)}'+('' if i>=l else '!'))
        off=np.flatnonzero(D.any(0)); bad=[F[i] for i in range(len(F)) if not(bm[0][i] and bm[1][i])]
        print(f"{n:14} {'done' if os.path.exists(d+'/done') or F[-1]>=(10800 if k=='L' else 3600) else 'part'} frames {len(F)} RAM {ram} bitmaps {bm[0].sum()} {bm[1].sum()} latches {la.sum()} screens {sc}/{len(G)} writes {' '.join(w)} RAM addr {[hex(0x4000+i) for i in off[:9]]} bad {bad[:4]}")
