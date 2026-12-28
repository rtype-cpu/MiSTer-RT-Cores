#!/usr/bin/env python3
"""switch tests: play/dip_<g>_<n>.txt  n = base, bits 0-2 of port 7000, 6 and 7 of port 6800 (one coin in each slot, start, play);
 cock_<g>: two players, bit 3 turned over, nobody moves so that the turn passes on ; hold_<g>: coins held 0.1, 0.5 and 2 s. Prints the job list"""
from mkplay import C,D
import random
USE={0:(0,1,2,6,7),1:(0,1,2,6,7),2:(0,1,2,6,7),3:(0,1,2,6,7),4:(0,1,2,6,7),5:(0,1,2,6,7),6:(0,1,2,6,7),7:(0,1,2,6,7),8:(0,1,2,6,7),9:(0,1,2,6,7)}
def wr(n,ev): open(f'play/{n}.txt','w').write(''.join('%d %s 0x%02x\n'%e for e in sorted(ev,key=lambda e:e[0])))
jobs=[]
for g in range(10):
    def sc(i1,i2):
        r=random.Random(300+g); ev=[(0,'in1',i1),(0,'in2',i2),(240,'in0',1),(248,'in0',0),(300,'in0',2),(308,'in0',0),(380,'in1',i1|1),(400,'in1',i1)]
        t=420
        while t<760: ev+=[(t,'in0',r.choice((4,8,0x14,0x18,0x10)))]; t+=r.randint(8,30)
        return ev+[(760,'in0',0)]
    for b in ('base',)+USE[g]:
        i1,i2=C[g],D[g]
        if b!='base':
            if b>3: i1^=1<<b
            else: i2^=1<<b
        n=f'dip_{g}_{b}'; wr(n,sc(i1,i2)); jobs.append((n,g,800))
    i1,i2=C[g],D[g]^8
    wr(f'cock_{g}',[(0,'in1',i1),(0,'in2',i2),(240,'in0',1),(248,'in0',0),(280,'in0',1),(288,'in0',0),(360,'in1',i1|2),(380,'in1',i1)]+[(500+k*37,'in0',(4,0x10,8,0)[k%4]) for k in range(40)]); jobs.append((f'cock_{g}',g,2400))
    i1,i2=C[g],D[g]
    wr(f'hold_{g}',[(0,'in1',i1),(0,'in2',i2),(240,'in0',1),(246,'in0',0),(300,'in0',1),(330,'in0',0),(390,'in0',1),(510,'in0',0)]); jobs.append((f'hold_{g}',g,600))
jobs.sort(key=lambda j:j[2])
for n,g,f in jobs: print(f'SHOW=1 KEEPRAM=1 SCRIPT=play/{n}.txt tools/pair.sh {n} {g} {f}')
