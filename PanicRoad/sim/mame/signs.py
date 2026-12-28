"""signs.py runs... : what each switch value does in the running game, core and MAME, last picture of the run"""
import sys,numpy as np
w=lambda r,a:int(r[a])|int(r[a+1])<<8
def txt(r): return ''.join(chr(c) if 32<=c<127 else ' ' for c in r[0x4000::4])
for n in sys.argv[1:]:
    o=[]
    for k in 'tm':
        try: r=np.memmap('out/%s/%s.ram'%(n,k),np.uint8,'r').reshape(-1,0x5000)[-1]
        except Exception: continue
        g=w(r,0x16a0); o.append((w(r,0x18e6),w(r,0x18e8),w(r,0x18ea),w(r,0x18ec),w(r,0x18ee),w(r,0x18f0),w(r,0x18f2),w(r,0x18f4),hex(int(r[0x18f9])),w(r,0x18fa),'balls',w(r,0x1654),'next bonus',w(r,0x187c)|w(r,0x187e)<<16,'gravity',g-65536 if g>32767 else g,'flags',int(r[0x18a0]) if 0 else ''))
    print(n,'EQUAL' if len(o)==2 and o[0]==o[1] else 'DIFFERENT' if len(o)==2 else '',o[0],'' if len(o)<2 or o[0]==o[1] else o[1])
