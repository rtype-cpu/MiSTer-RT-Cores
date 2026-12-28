"""boxes.py <run folder> : for every dot that no MAME frame around explains, is it in something that the program was changing?
Dots are counted in: sprite boxes that changed, tiles or columns that changed, colours that changed (any dot of the colour), nothing."""
import numpy as np, sys
g=sys.argv[1]; H,W=224,256; N=0x880+0x100+0x2000
ra,rb=[np.memmap(f'{g}/{k}.raw','<u4','r').reshape(-1,H,W) for k in 'tm']; ia,ib=[np.loadtxt(f'{g}/{k}.idx',int) for k in 'tm']; m=np.memmap(f'{g}/m.ram',np.uint8,'r').reshape(-1,N)
pw=[int(l.split()[3],16) for l in open(g+'/m.log') if ' frame ' in l]
B=lambda i: rb[ib[i]][::-1]&0xffffff
fr=0; tot=dict(sprite=0,tile=0,colour=0,nothing=0); bad=[]
for i in range(90,min(len(ia),len(ib))-1):
    x=ra[ia[i]]&0xffffff; q=(x!=B(i))&(x!=B(i-1))&(x!=B(i+1))
    if not q.any(): continue
    fr+=1; s=np.zeros((H,W),bool); t=np.zeros((H,W),bool)
    def put(a,y,x0,h,w):      # y in MAME's lines, both edges wrap
        for k in range(h):
            r=255-((y+k)&255)-16
            if 0<=r<H: a[r,[(x0+j)&255 for j in range(w)]]=1
    o=[m[k,0x880:0x980].astype(int) for k in (i-2,i-1,i,i+1)]
    for u,v in zip(o,o[1:]):
        for j in range(32):
            c=[u[4*j:4*j+4],v[4*j:4*j+4]]; l=(u[128:160]!=v[128:160]).any()
            if (c[0]!=c[1]).any() or l:
                for z in c: put(s,238-z[0],z[3],16,16)
        for j in range(32):
            if u[160+j]!=v[160+j]: t[:,j*8:j*8+8]=1
    vr=[m[k,0x80:0x880].reshape(32,32,2) for k in (i-2,i-1,i,i+1)]
    for u,v in zip(vr,vr[1:]):
        for ty,c in zip(*np.nonzero((u!=v).any(-1))):
            for z in (o[1],o[2]): put(t,(ty*8+15-z[160+c])&255,c*8,8,8)
    col=any(pw[k] for k in (i-1,i,i+1)); a=q&s; b=q&t&~s; r=q&~s&~t
    tot['sprite']+=int(a.sum()); tot['tile']+=int(b.sum()); tot['colour' if col else 'nothing']+=int(r.sum())
    if r.any() and not col: bad.append((i,int(r.sum()),[(int(p),int(c)) for p,c in np.argwhere(r)[:3]]))
print(g,'pictures with such dots',fr,tot); print(' unexplained:',len(bad),bad[:12])
