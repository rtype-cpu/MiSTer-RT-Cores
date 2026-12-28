#!/usr/bin/env python3
"""changes.py RUN FROM: where the picture changes from one frame to the next, and between pictures 3 s apart"""
import sys, numpy as np
p=sys.argv[1]; h=int(open(p+'.dim').read()); i=np.loadtxt(p+'.idx',int,ndmin=2)[:,0]; r=np.memmap(p+'.raw','<u4','r').reshape(-1,h,512)
def box(a,b):
    y,x=np.nonzero(r[i[a]]!=r[i[b]]); return None if len(y)==0 else (int(x.min()),int(x.max()),int(y.min()),int(y.max()),len(y))
s=int(sys.argv[2]); last=s; n=0
for f in range(s+1,len(i)):
    if i[f]!=i[f-1]:
        n+=1
        if n<60: print(f,'changed after',f-last,'pictures: dots, lines, count',box(f-1,f))
        last=f
print('changes',n)
for f in range(s,len(i)-178,60): print(f,'and 3 s later',box(f,f+178))
