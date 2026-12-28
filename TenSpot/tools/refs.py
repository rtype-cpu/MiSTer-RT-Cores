# which latch addresses does each game's program name (ld hl/(nn) operands 6000-7fff)
import re,collections
G=dict(A='svt1-a.a1 svt2-a.a2 svt3-a.a3',B='mct1-a.b1 mct2-a.b2 mct3-a.b3 mct4-a.b4',C='sct1-a.c1 sct2-a.c2 sct3-a.c3',D='mrt1-a.d1 mrt2-a.d2 mrt3-a.d3',E='uwt1-a.e1 uwt2-a.e2 uwt3-a.e3 uwt4-b.e4',F='bmt1-a.f1 bmt2-a.f2 bmt3-a.f3 bmt4-a.f4',H='rut1-a.h1 rut2-a.h2 rut3-a.h3 rut4-a.h4',J='kbt1-a.j1 kbt2-a.j2 kbt3-a.j3',K='omt1-a.k1 omt2-a.k2 omt3-a.k3',L='bat1-a.l1 bat2-a.l2 bat3-a.l3 bat4-a.l4')
import os
Z=os.path.dirname(os.path.abspath(__file__))+'/../rom/z/'
for g,l in G.items():
    d=b''.join(open(Z+f,'rb').read() for f in l.split()); c=collections.Counter()
    for i in range(len(d)-2):
        a=d[i+1]|d[i+2]<<8
        if 0x6000<=a<0x8000 and (a&0xff)<0x10 or a in(0x7800,):
            if d[i] in(0x32,0x3a,0x21,0x11,0x01,0x22,0x2a): c[(a,{0x32:'w',0x3a:'r',0x21:'hl',0x11:'de',1:'bc',0x22:'wh',0x2a:'rh'}[d[i]])]+=1
    print(g,len(d),' '.join('%04x%s%d'%(a,k,n) for (a,k),n in sorted(c.items())))
