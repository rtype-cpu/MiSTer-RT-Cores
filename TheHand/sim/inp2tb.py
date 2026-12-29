#!/usr/bin/env python3
"""inp2tb.py play.inp shift > script: MAME input script to tb script."""
import sys
F={'P1 Left':('p1',1),'P1 Right':('p1',2),'P1 Down':('p1',4),'P1 Up':('p1',8),'Service Mode':('p1',16),'P1 Paper':('p1',32),'P1 Scissors':('p1',64),'P1 Rock':('p1',128),
'P2 Left':('p2',1),'P2 Right':('p2',2),'P2 Down':('p2',4),'P2 Up':('p2',8),'Sound Test':('p2',16),'P2 Paper':('p2',32),'P2 Scissors':('p2',64),'P2 Rock':('p2',128),
'Coin 1':('dsw',1),'1 Player Start':('dsw',4),'2 Players Start':('dsw',8)}
D={'Cabinet':2,'Difficulty':16,'Bonus Life':32,'Lives':64,'Game Type':128}
v={'p1':255,'p2':255,'dsw':0xAD}; sh=int(sys.argv[2])
for l in open(sys.argv[1]):
    w=l.split()
    if len(w)<4: continue
    f=int(w[0]); n=' '.join(w[2:-1]); x=int(w[-1])
    if n in D: v['dsw']=v['dsw']&~D[n]|x; p='dsw'
    elif n in('Sound Test','Service Mode') : p,b=F[n]; v[p]=v[p]&~b|x if x in(0,b) else v[p]
    else: p,b=F[n]; v[p]=v[p]&~b if x else v[p]|b
    print(max(0,f+sh) if f>1 else 0,p,v[p])
