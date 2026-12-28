import os
# sstconv.py out.bin limit opcode... : 8088 v2 tests to a compact binary
import sys,gzip,json,struct,os,urllib.request
from concurrent.futures import ProcessPoolExecutor
B=os.path.dirname(os.path.dirname(os.path.abspath(__file__)))+'/work/sst/'; U='https://raw.githubusercontent.com/SingleStepTests/8088/main/v2/'
R='ax cx dx bx sp bp si di es cs ss ds ip flags'.split()
meta=json.load(open(B+'metadata.json'))['opcodes']
def mask(o):
    a=o.split('.'); m=meta[a[0]]
    if len(a)>1: m=m['reg'][a[1]]
    return m.get('flags-mask',0xffff)
def conv(a):
    o,lim=a; p=B+o+'.gz'
    if not os.path.exists(p): urllib.request.urlretrieve(U+o+'.json.gz',p+'.t'); os.rename(p+'.t',p)
    out=[]; m=mask(o); T=json.load(gzip.open(p)); st=max(1,len(T)//lim)
    for t in T[::st][:lim]:
        i=t['initial']; f=dict(i['regs']); f.update(t['final']['regs'])
        b=struct.pack('<16s',(o+' '+t['name'])[:16].encode())+struct.pack('<14H',*[i['regs'][r] for r in R])+struct.pack('<14H',*[f[r] for r in R])+struct.pack('<HHHHH',m,len(i['ram']),len(t['final']['ram']),len(i['queue']),len(t['cycles']))
        for x in i['ram']+t['final']['ram']: b+=struct.pack('<IB',*x)
        b+=bytes(i['queue']+[0]*(4-len(i['queue'])))
        for c in t['cycles']: b+=struct.pack('<IBB',c[1],int(c[8][1]) if c[8][1].isdigit() else (0 if c[8]=='Ti' else 5),'-FSE'.index(c[9])|(c[0]<<4))
        out.append(b)
    return b''.join(out)
if __name__=='__main__':
    with ProcessPoolExecutor(12) as e: d=list(e.map(conv,[(o,int(sys.argv[2])) for o in sys.argv[3:]]))
    open(sys.argv[1],'wb').write(b''.join(d))
