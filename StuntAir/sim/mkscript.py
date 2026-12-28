#!/usr/bin/env python3
"""mkscript.py <file> <attract|play|two> <seed> <frames> <DSWA> <DSWB> [first frame]: inputs for a run."""
import random,sys
out,kind,seed,last,da,db=sys.argv[1],sys.argv[2],int(sys.argv[3]),int(sys.argv[4]),int(sys.argv[5],0),int(sys.argv[6],0); random.seed(seed)
f=int(sys.argv[7]) if len(sys.argv)>7 else 600
o=[(0,'dswa',da),(0,'dswb',db)]
if kind!='attract':
    while f<last:
        for i in range(2 if kind=='two' else 1): o+=[(f,'in3',0xF7),(f+6,'in3',0xFF)]; f+=30
        o+=[(f,'in3',0xFD if kind=='two' else 0xFE),(f+10,'in3',0xFF)]; f+=20
        e=f+3000
        while f<min(e,last):
            d=random.choice([0x10,0x20,0x40,0x80,0x30,0xA0,0x50,0xC0,0]); b=random.choice([0,1,1,2]); n=random.randint(8,40)
            o+=[(f,'in2',0xFF^d),(f+4,'in2',0xFF^d^b),(f+9,'in2',0xFF^d)]; f+=max(n,10)
        o+=[(f,'in2',0xFF)]; f+=60
open(out,'w').write(''.join(f'{a} {b} 0x{c:02X}\n' for a,b,c in sorted(o,key=lambda t:t[0])))
