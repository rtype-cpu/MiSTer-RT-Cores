import sys
from capstone import *
d=open(sys.argv[1],'rb').read()[:0x20000]; a=int(sys.argv[2],16); e=int(sys.argv[3],16)
m=Cs(CS_ARCH_M68K,CS_MODE_M68K_000)
while a<e:
    i=next(m.disasm(d[a:a+12],a),None)
    if i is None: print('%06x  dc.w %02x%02x'%(a,d[a],d[a+1])); a+=2; continue
    print('%06x  %-8s %s'%(a,i.mnemonic,i.op_str)); a+=i.size
