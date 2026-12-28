#!/usr/bin/env python3
"""lines.py list(.lst of MAME) lines(.lin of the core): every line the core draws against the end points MAME computes from its own lists"""
import sys,struct
def lists(fn):
    d=open(fn,'rb').read();p=0;L=[]
    while p+8<=len(d):
        n,k=struct.unpack('<ii',d[p:p+8]);p+=8;L.append(struct.unpack('<%dH'%k,d[p:p+2*k]));p+=2*k
    return L
s=lambda v:v-4096 if v&0x800 else v
def decode(w):                     # as in cchasm.cpp, 16.16 numbers; the core turns x round when it draws
    x=y=rx=ry=c=0;o=[]
    for v in w:
        op=v>>12;d=v&0xfff
        if op==0:break
        if op==2:c=d^0xfff
        elif op==3:ry=s(d)<<5
        elif op==4:y=s(d)<<16
        elif op==5:rx=s(d)<<5
        elif op==6:x=s(d)<<16
        elif op==7:
            a=(x>>16,y>>16);x+=s(d)*rx;y+=s(d)*ry;o.append(a+(x>>16,y>>16,c))
    return o
A=[decode(w) for w in lists(sys.argv[1])];P=[];cur=[]
for l in open(sys.argv[2]):
    if l[0]=='E':P.append(cur);cur=[];continue
    q=l.split()
    if len(q)==5:cur.append(tuple(map(int,q[:4]))+(int(q[4],16),))
n=min(len(A),len(P));best=None
for o in range(-2,3):              # the first picture may be missing on one side
    e=sum(1 for i in range(n) if 0<=i+o<len(P) and P[i+o]==A[i])
    if best is None or e>best[0]:best=(e,o)
e,o=best;t=g=0;bad=[]
for i in range(n):
    if not 0<=i+o<len(P):continue
    a,b=A[i],P[i+o];k=sum(x==y for x,y in zip(a,b));t+=len(a);g+=k
    if a!=b:bad.append((i,len(a),len(b),len(a)-k))
print(f'pictures {n}, drawn exactly as MAME {e}; lines {t}, equal {g}; offset {o}')
print('others (picture, lines MAME, lines core, different):',bad[:12])
