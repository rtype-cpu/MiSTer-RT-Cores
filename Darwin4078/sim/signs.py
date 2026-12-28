#!/usr/bin/env python3
"""signs.py : what the game made of the DIP switches, from the memory of the core (t.ram) and of MAME (m.ram); and the half turn with the flip switch"""
import numpy as np
def ram(n,w):
    r=np.memmap(f'out/{n}/{w}.ram',np.uint8,'r').reshape(-1,0x1100); return lambda a:r[:,a-0x1000+0x100 if a>=0x1000 else a]
for n in 'flip0 flip1 dip1 dip2 dip3 dip4'.split():
    for w in 'tm':
        g=ram(n,w); i=320
        c=g(0x1b63); cr=' '.join(f'{k}:{c[k]:x}' for k in range(1,len(c)) if c[k]!=c[k-1])
        print(n,w,'A %d coin(s) %d credit(s)'%(g(0x18cb)[i],g(0x18cd)[i]),'| B %d/%d'%(g(0x18cc)[i],g(0x18ce)[i]),'| cocktail',g(0x18cf)[i],'bonus',g(0x18d0)[i],'difficulty',g(0x18d1)[i],
          '| lives at start',g(0x1b88)[340],'players',g(0x1b87)[340],'| credits',cr)
    s=[l.split() for l in open(f'out/{n}/t.log')]; f=0;q=[]
    for t in s:
        if t[1]=='frame': f=int(t[2],16)
        elif t[1]=='reg' and t[2]=='0802': q.append((f,t[3]))
    print('   sound commands',q[:14])
def L(p):
    r=np.memmap(p+'.raw','<u4','r'); return r.reshape(-1,240,256)&0xffffff, np.loadtxt(p+'.idx',int)
for p in 'vm':
    a,ia=L('out/flip0/'+p);b,ib=L('out/flip1/'+p);n=e=0;bad=[];seen=set()
    for i in range(min(len(ia),len(ib))):
        if ia[i]<0 or ib[i]<0: continue
        n+=1;x=a[ia[i]];y=b[ib[i]][::-1,::-1];seen.add(int(ia[i]))
        if np.array_equal(x,y): e+=1
        else: bad.append((i,int((x!=y).sum()),sorted(set(np.nonzero(x!=y)[1].tolist()))[:4]))
    print({'v':'core','m':'MAME'}[p],'half turn: frames',n,'different pictures',len(seen),'equal',e,bad[:10])
