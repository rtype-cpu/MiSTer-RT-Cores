#!/usr/bin/env python3
"""compare.py mame sim: drawing lists at each start, sound commands, writes to the AY chips and to the 68000"""
import sys,struct
def lists(fn):
    d=open(fn,'rb').read();p=0;L=[]
    while p+8<=len(d):
        n,k=struct.unpack('<ii',d[p:p+8]);p+=8;L.append(d[p:p+2*k]);p+=2*k
    return L
def events(fn):
    E={'C':[],'Z':[]};F=[]
    for l in open(fn):
        q=l.split()
        if q[0]=='F':F.append(float(q[2]))
        elif q[0] in E:E[q[0]].append((int(q[1]),q[2],q[3]))
        elif q[0]=='WDOG':print('WATCHDOG',l)
    return E,F
m,s=sys.argv[1:3];A=lists(m+'.lst');B=lists(s+'.lst');n=min(len(A),len(B))
D=[i for i in range(n) if A[i]!=B[i]]
print(f'lists: {n} compared, {n-len(D)} equal, first different {D[:8]}')
if D:
    late=sum(1 for i in D if i>0 and i+1<n and (B[i] in A[i-1:i+2]));print('  of the different ones equal to a neighbour:',late)
(E,FA),(G,FB)=events(m+'.ev'),events(s+'.ev')
off=[b-a for a,b in zip(FA,FB)]
print(f'start of picture: {off[0]*1e6:.0f} us at the first, {off[-1]*1e6:.0f} us at the last, {max(off)*1e6:.0f} us most')
def first(t,a,b):
    x=[q[1:] for q in a];y=[q[1:] for q in b];j=0;c=min(len(x),len(y))
    while j<c and x[j]==y[j]:j+=1
    sh=max([abs(p[0]-q[0]) for p,q in zip(a[:j],b[:j])] or [0])
    print(f'{t}: {len(x)} and {len(y)} writes, first {j} equal, at most {sh} pictures apart'+(f', then picture {a[j][0]} {x[j]} / {b[j][0]} {y[j]}' if j<c else ''))
first('68000 to audio board',E['C'],G['C'])
def chip(L,regs,changes=False):
    o=[]
    for q in L:
        if q[1] in regs and not(changes and o and o[-1][1:]==q[1:]):o.append(q)
    return o
first('Z80 to AY 1',chip(E['Z'],('00','01')),chip(G['Z'],('00','01')))
first('Z80 to AY 2',chip(E['Z'],('20','21')),chip(G['Z'],('20','21')))
first('Z80 to 68000, low',chip(E['Z'],('40',)),chip(G['Z'],('40',)))
first('Z80 to 68000, high (changes)',chip(E['Z'],('41',),True),chip(G['Z'],('41',),True))
first('coin flag cleared',[q[:2]+('',) for q in chip(E['Z'],('61',))],[q[:2]+('',) for q in chip(G['Z'],('61',))])
