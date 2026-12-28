"""signs.py : what the games did with the switches, read from the RAM of the core's runs vpd0-7 and vld0-7"""
import sys, numpy as np, re, os
for g in sys.argv[1:]:
    for i in range(8):
        n=(f"out/v{g}d{i}/" if g in "pl" else f"out/S{g}d{i}/")
        if not os.path.exists(n+'t.ram'): continue
        r=np.fromfile(n+'t.ram','u1').reshape(-1,0x1800); d=open(n+'result.txt').readline().split('switches ')[1].split()[:2]
        c=0x2f if g!="l" else 0x22
        w=[int(l.split()[3],16)&3 for l in open(n+'t.log') if ' main 02' in l]
        lives=r[470:700,0xe0].max() if g!="l" else r[470:520,0x47].max()
        print(g,i,*d,'credits before, after coin 1, coin 2, coin 2, coin 1, start:',*['%02x'%r[f,c] for f in (199,250,310,370,430,470)],'| lives %s'%(None if lives is None else '%02x'%lives),'flip',sorted(set(w)),'' if g!="l" else 'mark at 0460 on the title: %02x'%r[150,0x460])
