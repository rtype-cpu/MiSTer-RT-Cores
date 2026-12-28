# DC solution of the Video IV colour amplifiers. All nodes of both amplifiers and the common node together (Newton, damped).
import numpy as np
# Y, R-Y, B-Y of the 16 colours, TMS9928A data manual table 2-3 (parts of the white-black swing)
T=[(0,.47,.47),(0,.47,.47),(.53,.07,.20),(.67,.17,.27),(.40,.40,1.),(.53,.43,.93),(.47,.83,.30),(.73,0,.70),(.53,.93,.27),(.67,.93,.27),(.73,.57,.07),(.80,.57,.17),(.47,.13,.23),(.53,.73,.67),(.80,.47,.47),(1.,.47,.47)]
VT=.0259; IS=1e-14; BN=BP=250.
def ex(x): x=x/VT; return np.where(x<34,np.exp(np.minimum(x,34)),np.exp(34.)*(1+x-34))
def tr(vbe,vce,B):      # Ebers-Moll with saturation: collector and base current
    vbc=vbe-vce; f=IS*(ex(vbe)-1); r=IS*(ex(vbc)-1); return f-r-r/3., f/B+r/3.
def res(x,kind,sigs,load):
    F=[]; tot=-x[8]/load if load else 0
    for a in (0,1):
        vb,ve,vc,vo=x[4*a:4*a+4]; y,r,b=sigs[a]
        if kind=='G': ib=(y-vb)/374-vb/1500; ie=(0-ve)/330+(r-ve)/1180+(b-ve)/2260; rf=420
        else: s,rs=(r,3740) if kind=='R' else (b,3400); ib=(y-vb)/1580+(s-vb)/rs-vb/1000; ie=-ve/330; rf=1500
        ic,ibn=tr(vb-ve,vc-ve,BN); ip,ibp=tr(5-vc,5-vo,BP)
        i=(vo-x[8])/470; tot+=i
        F+=[ib-ibn, ie+ic+ibn+(vo-ve)/rf, (5-vc)/1000+ibp-ic, ip-(vo-ve)/rf-i]
    return np.array(F+[tot])
last={}
def out(kind,p,s,vb,dv,load=0):
    sig=lambda c:tuple(vb+q*dv for q in c)
    S=(sig(p),sig(s)); x=np.array([1.3,.65,4.3,2.,1.3,.65,4.3,2.,2.])
    F=res(x,kind,S,load)
    for it in range(3000):
        J=np.empty((9,9))
        for j in range(9):
            h=1e-7; q=x.copy(); q[j]+=h; J[:,j]=(res(q,kind,S,load)-F)/h
        d=np.linalg.solve(J,-F); m=abs(d).max(); d*=min(1,.03/m) if m else 1
        x=x+d; F=res(x,kind,S,load)
        if m<1e-9: break
    assert abs(F).max()<1e-8,(kind,p,s,abs(F).max())
    return x[8]
if __name__=='__main__':
    # colour pair -> R G B, written as a table; other chip levels as arguments: colours.py 2.0 1.0
    import sys
    vb,dv=(float(q) for q in sys.argv[1:3]) if len(sys.argv)>2 else (2.3,1.0)
    m={}
    for k in 'RGB':
        o={(i,j):out(k,T[max(i,1)],T[max(j,1)],vb,dv) for i in range(16) for j in range(i,16)}
        z,w=o[0,0],o[0,15]
        for p,v in o.items(): m.setdefault(p,[]).append(max(0,min(255,round(255*(v-z)/(w-z)))))
    for (i,j),(r,g,b) in m.items(): print(f'{i:X}{j:X} {r:02X}{g:02X}{b:02X}')
