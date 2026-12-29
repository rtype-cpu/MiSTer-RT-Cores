#!/usr/bin/env python3
"""cmp_ram.py mame.ram ours.ram: follows the video RAM (C000-D3FF) and scroll through both runs."""
import sys, numpy as np
def load(p):
    a=np.fromfile(p,np.uint8); a=a[:len(a)//7176*7176].reshape(-1,7176); return a
a,b=load(sys.argv[1]),load(sys.argv[2])
f=lambda r:(r[8:8+0x1400].tobytes(), r[6], r[4]&7)
A=[f(r) for r in a]; B=[f(r) for r in b]
# ours frame i belongs to MAME frame i+k, k may drift
k=None; miss=0; hist=[]
for i,s in enumerate(B):
    c=[j for j in range(-40,41)] if k is None else sorted(range(k-6,k+7),key=lambda j:abs(j-k))
    for j in c:
        if 0<=i+j<len(A) and A[i+j]==s:
            if k is None and i<25: pass
            if j!=k: hist.append((i,j)); k=j
            break
    else:
        miss+=1
        if miss<=8 or '-v' in sys.argv:
            q=min((x for x in range(-3,4) if 0<=i+(k or 0)+x<len(A)),key=lambda x:np.count_nonzero(a[i+(k or 0)+x][8:0x1408]!=b[i][8:0x1408]),default=None)
            if q is not None:
                e=np.flatnonzero(a[i+(k or 0)+q][8:0x1408]!=b[i][8:0x1408]); print('no match at',i,'near',q,'bytes',len(e),[hex(0xc000+x) for x in e[:6]],'scroll',a[i+(k or 0)+q][6],b[i][6])
print(f'{len(B)} frames, {len(B)-miss} found in MAME, {miss} not; offsets {hist[:12]}{"..." if len(hist)>12 else ""} ({len(hist)})')
