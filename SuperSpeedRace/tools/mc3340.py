#!/usr/bin/env python3
"""DC solution of the MC3340 (Motorola schematic) at 5 V: output against input and control voltage."""
import numpy as np
N=dict((n,i) for i,n in enumerate('b1 d1 e1 b2 b3 e4 c5a e5 b6 b4 c6 e10 b7 r7 d2 b8 d3 c8 e8'.split()))
VCC=5.0; VT=.02586
def solve(vin,vc,x=None):
    """vin: voltage at the input pin above its own bias, or None for open; returns out, bias"""
    n=len(N)
    if x is None: x=np.full(n,1.0)
    def f(x):
        F=np.zeros(n); J=np.zeros((n,n))
        v=lambda a: x[N[a]] if isinstance(a,str) else a
        def cur(a,i,dd):
            if isinstance(a,str):
                F[N[a]]+=i
                for b,g in dd:
                    if isinstance(b,str): J[N[a],N[b]]+=g
        def R(a,b,r):
            i=(v(a)-v(b))/r; cur(a,i,[(a,1/r),(b,-1/r)]); cur(b,-i,[(a,-1/r),(b,1/r)])
        def ex(u,s): 
            um=.95; 
            if u>um: e=np.exp(um/VT); return s*(e*(1+(u-um)/VT)-1), s*e/VT
            e=np.exp(u/VT); return s*(e-1), s*e/VT
        def D(a,b,s=1e-15):
            i,g=ex(v(a)-v(b),s); g+=1e-12; cur(a,i,[(a,g),(b,-g)]); cur(b,-i,[(a,-g),(b,g)])
        def Q(c,b,e,s=1e-13,bf=100.,br=1.):
            i1,g1=ex(v(b)-v(e),s); i2,g2=ex(v(b)-v(c),s)
            ic=i1-i2*(1+1/br); ib=i1/bf+i2/br
            cur(c,ic,[(b,g1-2*g2),(e,-g1),(c,2*g2)]); cur(b,ib,[(b,g1/bf+g2),(e,-g1/bf),(c,-g2)])
            cur(e,-ic-ib,[(b,-(g1-2*g2)-(g1/bf+g2)),(e,g1+g1/bf),(c,-2*g2+g2)])
        R(VCC,'b1',5100); D('b1','d1'); R('d1',0.,4700); Q(VCC,'b1','e1'); R('e1','b2',750); R('e1','b3',750)
        R('b2',0.,10000); R('b3',vc,3900); Q(VCC,'b2','b6'); Q(VCC,'b3','b4')
        R(VCC,'r7',5100); D('r7','d2'); R('d2',0.,510)
        inp = 'r7' if vin is None else None
        # input pin: bias through 20k, driven stiffly in the test
        vb = v('r7')+ (vin or 0.0)
        # treat the base as a stiff source: only its value matters
        i1,g1=ex(vb-v('e5'),1e-13); i2,g2=ex(vb-v('c5a'),1e-13); ic=i1-2*i2
        cur('c5a',ic,[('e5',-g1),('c5a',2*g2),('r7',g1-2*g2)]); cur('e5',-(i1*(1.01)-i2),[('e5',1.01*g1),('c5a',-g2),('r7',-(1.01*g1-g2))])
        R('e5',0.,1300)
        Q(VCC,'b4','c5a'); Q('c6','b6','c5a'); R('b6',0.,5100); Q(VCC,'b6','c8'); Q('c6','b4','c8'); R('b4',0.,5100)
        R('e8',0.,1500); Q('c8','b8','e8'); R(VCC,'b8',5100); D('b8','d3'); R('d3',0.,510)
        R(VCC,'c6',6200); Q(VCC,'c6','e10'); R('e10',0.,5100); 
        for k in ('e4','b7','d2'): 
            if k!='d2': cur(k,v(k)*1e-3,[(k,1e-3)])
        return F,J
    for it in range(400):
        F,J=f(x)
        dx=np.linalg.solve(J+1e-15*np.eye(n),-F); m=np.abs(dx).max(); x=x+dx*min(1,.15/m if m>0 else 1)
        if m<1e-9: break
    return x[N['e10']],x[N['r7']],x
if __name__=='__main__':
    for vc in (0,.4,.8,1.0,1.24,1.6,2.0,2.4,3,3.5,4,4.6):
        x=None; o=[]
        for vi in (-.9,-.6,-.3,-.1,0,.1,.3,.6,.9,1.2):
            r=solve(vi,vc,x); x=r[2]; o.append(r[0])
        print(vc,'bias %.3f'%r[1],' '.join('%.3f'%v for v in o),'gain %.3f'%((o[5]-o[3])/.2))
