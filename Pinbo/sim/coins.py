"""coins.py prefix address : the counter of credits and when it changed"""
import sys, numpy as np
r=np.fromfile(sys.argv[1]+'.ram','u1').reshape(-1,0x1800)[:,int(sys.argv[2],16)]; p=None
for i,x in enumerate(r):
    if x!=p: print(f'frame {i}: {x:02x}'); p=x
