#!/usr/bin/env python3
"""pausecmp.py a b : are all files of two runs the same (one of them with pauses)"""
import sys,os,numpy as np
a,b=sys.argv[1:3]
for e in ('ram','log','idx','raw','s16'):
    x,y=(np.memmap(f'{p}.{e}',np.uint8,'r') if os.path.getsize(f'{p}.{e}') else np.zeros(0,np.uint8) for p in (a,b)); n=min(len(x),len(y))
    if e=='ram':
        k=0x1100;u,v=x[:n//k*k].reshape(-1,k),y[:n//k*k].reshape(-1,k);d=(u!=v).any(1);print('ram: frames',len(d),'different',int(d.sum()),'first',int(d.argmax()) if d.any() else '-')
    elif e=='s16':
        u,v=x[:n&~1].view('<i2').astype(int),y[:n&~1].view('<i2').astype(int);print('sound: samples',len(u),'different',int((u!=v).sum()),'most',int(abs(u-v).max()) if len(u) else 0,'size',len(x),len(y))
    else: print(e+':','same' if len(x)==len(y) and (x[:n]==y[:n]).all() else 'DIFFERENT',len(x),len(y))
