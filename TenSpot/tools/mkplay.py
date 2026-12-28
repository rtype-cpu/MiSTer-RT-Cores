#!/usr/bin/env python3
"""mkplay.py : test scripts for the ten games in play/. Port values as the program reads them.
 demo_g  nothing pressed ; play_g  coin, start 1, random play, new coin and start again and again ; two_g the same with two coins and start 2"""
import random
C=[0x00,0x40,0x40,0x40,0x40,0x40,0x40,0x40,0x40,0x00]     # coinage switches: one coin, one credit
D=[0,0,0,0,0,0,0,0,0,0x0c]                              # IN2: Battle of Atlantis counts these two the other way round
def play(name,g,frames,coins,start,seed,in2=None,first=300,again=1500,pl=0):
    r=random.Random(seed); ev=[(0,'in1',C[g]),(0,'in2',D[g] if in2 is None else in2)]; coin=set()
    in0={};in1={}
    t=first
    while t<frames:
        for c in range(coins):
            for k in range(8): coin.add(t+c*30+k)
        s=t+coins*30+40
        for k in range(20): in1[s+k]=start
        t+=again
    stick=0;fire=0;hold=0
    for f in range(first+130,frames):
        if hold==0: stick=r.choice([0,4,8,4,8,0x20,0x80,0,4,8]); hold=r.randint(4,40)
        hold-=1
        if r.random()<0.12: fire^=0x10
        v=stick|fire; in0[f]=v
    o0=o1=None
    for f in range(frames):
        a=in0.get(f,0)|(1 if f in coin else 0); st=in1.get(f,0)
        b=C[g]|st|((a&0x3c) if pl else 0)
        if a!=o0: ev.append((f,'in0',a)); o0=a
        if b!=o1: ev.append((f,'in1',b)); o1=b
    open(f'play/{name}.txt','w').write(''.join('%d %s 0x%02x\n'%e for e in ev))
if __name__=='__main__':
    for g in range(10):
        open(f'play/demo_{g}.txt','w').write('0 in1 0x%02x\n0 in2 0x%02x\n'%(C[g],D[g]))
        play(f'play_{g}',g,5400,1,1,100+g); play(f'two_{g}',g,5400,2,2,200+g)
