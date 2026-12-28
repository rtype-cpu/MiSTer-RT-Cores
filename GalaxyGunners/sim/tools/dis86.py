import os
import sys; sys.path.insert(0,os.path.dirname(os.path.dirname(os.path.abspath(__file__)))+'/work/py')
from capstone import *
# recursive-descent 8086 listing: dis.py main|snd outfile
R=os.path.dirname(os.path.dirname(os.path.abspath(__file__)))+'/roms/'
def load(k):
    m=bytearray(b'\xff'*0x100000)
    if k=='main':
        for f,a in(('gg03',0x10000),('gg02',0x20000),('gg01',0x70000),('gg01',0xf0000)): m[a:a+65536]=open(R+f+'.bin','rb').read()
    else:
        d=open(R+'gg20.bin','rb').read()
        for a in range(0xc0000,0x100000,65536): m[a:a+65536]=d
    return m
def run(m,entries,norm=lambda c:c):
    md=Cs(CS_ARCH_X86,CS_MODE_16); seen={}; todo=list(entries)
    while todo:
        cs,ip=todo.pop()
        while True:
            cs=norm(cs); a=(cs*16+ip)&0xfffff
            if a in seen: break
            i=next(md.disasm(bytes(m[a:a+12]),ip,1),None)
            if i is None: seen[a]=(cs,ip,1,'db %02x'%m[a]); break
            seen[a]=(cs,ip,i.size,i.mnemonic+' '+i.op_str); mn=i.mnemonic
            if mn in('ret','retf','iret','hlt') : break
            if mn in('ljmp','lcall') and '[' not in i.op_str:
                s,o=i.op_str.replace(',',':').split(':'); todo.append((int(s,16),int(o,16)))
                if mn=='ljmp': break
            elif mn[0]=='j' or mn in('call','loop','loope','loopne'):
                if i.op_str.startswith('0x') or i.op_str.isdigit(): todo.append((cs,int(i.op_str,16)&0xffff))
                if mn=='jmp': break
            ip=(ip+i.size)&0xffff
    return seen
if __name__=='__main__':
    k=sys.argv[1]; m=load(k)
    e=[(0xffff,0)]
    for x in sys.argv[3:]: s,o=x.split(':'); e.append((int(s,16),int(o,16)))
    seen=run(m,e); last=None
    with open(sys.argv[2],'w') as f:
        for a in sorted(seen):
            cs,ip,n,t=seen[a]
            if last not in(None,a): f.write('\n')
            f.write('%05x %04x:%04x %-14s %s\n'%(a,cs,ip,bytes(m[a:a+n]).hex(),t)); last=a+n
