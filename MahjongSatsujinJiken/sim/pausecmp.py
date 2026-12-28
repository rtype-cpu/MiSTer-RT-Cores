#!/usr/bin/env python3
"""pausecmp.py A B: a run with pauses against the same run without: pictures and log lines (the times without the pauses)"""
import sys, numpy as np
def rd(p):
    L=[l.split() for l in open(p+'.log')]; i=np.loadtxt(p+'.idx',int,ndmin=2)[:,0]; h=int(open(p+'.dim').read())
    return [x[1:] for x in L],np.array([float(x[0]) for x in L]),i,np.memmap(p+'.raw','<u4','r').reshape(-1,h,512)
a,b=(rd(p) for p in sys.argv[1:3]); n=min(len(a[0]),len(b[0])); d=[k for k in range(n) if a[0][k]!=b[0][k]]
m=min(len(a[2]),len(b[2])); bad=[f for f in range(m) if (a[3][a[2][f]]!=b[3][b[2][f]]).any()]
def coins(L):
    c=o=0
    for x in L:
        if x[0]=='out' and x[1]=='b0': v=int(x[2],16)>>1&1; c+=v&~o; o=v
    return c
print(f'log lines {len(a[0])} / {len(b[0])}, different {len(d)} {d[:3]}, times apart up to {abs(a[1][:n]-b[1][:n]).max():.3f} us; pictures {len(a[2])} / {len(b[2])}, different {len(bad)} {bad[:5]}; coins counted {coins(a[0])} / {coins(b[0])}')
