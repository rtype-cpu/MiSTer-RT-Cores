#!/usr/bin/env python3
"""joins the unzipped ROMs of tenspot to the image the .mra makes -> rom/rom.bin (tests only, stays out of the core)"""
import os
Z=os.path.dirname(os.path.abspath(__file__))+'/../rom/'
P=[('svt',3,'a'),('mct',4,'b'),('sct',3,'c'),('mrt',3,'d'),('uwt',4,'e'),('bmt',4,'f'),('rut',4,'h'),('kbt',3,'j'),('omt',3,'k'),('bat',4,'l')]
C=['clr3.a7','clr2.b7']+['clr1.%s7'%c for c in 'cdefhjkl']
FX={'svt5-a.a5':'syt5-a.a5','svt6-a.a6':'svt5-a.a6','uwt4-a.e4':'uwt4-b.e4'}
def layout():
    o=[]
    for n,k,s in P:
        for i in range(1,5): o.append((FX.get(f'{n}{i}-a.{s}{i}',f'{n}{i}-a.{s}{i}') if i<=k else None,0x1000))
    for n,k,s in P:
        for i in (5,6): f=f'{n}{i}-a.{s}{i}'; o.append((FX.get(f,f),0x1000))
    o+=[(c,32) for c in C]+[(None,0x200-320),('u1.u1',0x100),(None,0x500),('tenu2-d.u2',0x800)]
    return o
if __name__=='__main__':
    b=b''
    for f,n in layout():
        d=open(Z+'z/'+f,'rb').read() if f else bytes([255 if n==0x1000 else 0])*n
        assert len(d)==n,(f,len(d),n); b+=d
    assert len(b)==0x3d000; open(Z+'rom.bin','wb').write(b)
