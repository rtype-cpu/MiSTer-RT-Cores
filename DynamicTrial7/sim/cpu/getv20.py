# fetch the recordings of a real V20 (github.com/SingleStepTests/v20, MIT) and keep N of each file in one small binary
import json,gzip,io,struct,sys,urllib.request,concurrent.futures as cf,re
N=int(sys.argv[1]); out=sys.argv[2]
base='https://raw.githubusercontent.com/SingleStepTests/v20/main/'
def get(p):
    for i in range(4):
        try: return urllib.request.urlopen(urllib.request.Request(base+p,headers={'User-Agent':'generic-client'}),timeout=120).read()
        except Exception as e: err=e
    raise err
t=[x['path'] for x in json.load(open('tree.json'))['tree'] if re.match(r'v1_native/.*json.gz',x['path'])]
meta=json.loads(get('v1_native/metadata.json'))['opcodes']; json.dump(meta,open('meta.json','w'))
R=['ax','cx','dx','bx','sp','bp','si','di','es','cs','ss','ds','ip','flags']
def one(p):
    n=p.split('/')[1][:-8]; op,_,reg=n.partition('.')
    m=meta.get(op,{}); m=m.get('reg',{}).get(reg,m) if reg else m
    mask=m.get('flags-mask',65535); st=m.get('status','?')
    d=json.loads(gzip.decompress(get(p))); b=b''; step=max(1,len(d)//N)
    for x in d[::step][:N]:
        i,f=x['initial'],x['final']; r0=[i['regs'][k] for k in R]; r1=[f['regs'].get(k,i['regs'][k]) for k in R]
        b+=struct.pack('<16s14H14H3H',n.encode(),*r0,*r1,mask,len(i['ram']),len(f['ram']))+b''.join(struct.pack('<IB',a,v) for a,v in i['ram']+f['ram'])
    return n,st,b
with cf.ThreadPoolExecutor(4) as ex, open(out,'wb') as f:
    s={}
    for n,st,b in ex.map(one,t): f.write(b); s.setdefault(st,[]).append(n)
for k in s: print(k,len(s[k]),*s[k])
