#!/usr/bin/env python3
"""mctable.py: the MC3340 as a table, output against control voltage (32 rows, 0.1 V) and input (64 columns, 1/32 V from -1.5 V)"""
import os,sys,numpy as np
from mc3340 import solve
T=np.zeros((32,64)); x0=None
for j in range(32):
    x0=solve(0,j*.1,x0)[2]
    for R in (range(48,64),range(48,-1,-1)):
        y=x0
        for i in R: r=solve(min(i/32-1.5,.42),j*.1,y); y=r[2]; T[j,i]=r[0]
np.savetxt(os.path.join(os.path.dirname(os.path.abspath(__file__)),'mc3340.txt'),T,'%.4f')
