"""score.py dir... : the numbers for the accuracy table"""
import sys,os,difflib,numpy as np
S=256*224*4;L=0x8a0
def pics(d,p):
    n=os.path.getsize(f'{d}/{p}.raw')//S; return [int(x) for x in open(f'{d}/{p}.idx') if x.strip()],np.memmap(f'{d}/{p}.raw',np.uint32,'r',shape=(n,224,256))
def writes(d,p,N):
    f=0;a=[];r=[]
    for l in open(f'{d}/{p}.log',errors='replace'):
        w=l.split()
        if len(w)<4: continue
        if w[1]=='frame': f+=1
        elif f>=N: break
        elif w[1] in('ay1','ay2'): a.append((w[1],w[2],w[3]))
        elif w[1] in('cmd','rsp') or w[1]=='reg' and w[2]!='e000': r.append((w[1],w[2],w[3]))
    return a,r
def pairs(o):
    s={};q=[]
    for c,a,v in o:
        if a[-1]=='0': s[c]=v
        else: q.append((c,s.get(c),v))
    return q
def common(a,b): return sum(m.size for m in difflib.SequenceMatcher(None,a,b,autojunk=False).get_matching_blocks())
for d in sys.argv[1:]:
    (mi,mr),(ti,tr)=pics(d,'m'),pics(d,'t');N=min(len(mi),len(ti));mc,tc={},{}
    def h(c,r,i):
        if i not in c: c[i]=hash((r[i]&0xffffff).tobytes())
        return c[i]
    same=one=0
    for f in range(N):
        t=h(tc,tr,ti[f])
        if t==h(mc,mr,mi[f]): same+=1
        elif any(0<=g<len(mi) and t==h(mc,mr,mi[g]) for g in(f-1,f+1)): one+=1
    # the same with one constant shift for the whole run: MAME hands over the picture before the one being drawn
    fix={k:sum(h(tc,tr,ti[f])==h(mc,mr,mi[f+k]) for f in range(N) if 0<=f+k<len(mi)) for k in(-2,-1,0,1,2)}
    (ma,mw),(ta,tw)=writes(d,'m',N),writes(d,'t',N)
    out=[]
    for c in('ay1','ay2'):
        x=[q for q in pairs(ma) if q[0]==c];y=[q for q in pairs(ta) if q[0]==c];out.append((common(x,y),len(x),len(y)))
    def split(o,k): return [q for q in o if (q[0]=='reg')==k]
    a,b=split(mw,True),split(tw,True);c,e=split(mw,False),split(tw,False)
    print(f"{os.path.basename(d)}: {N} frames {N/60:.1f} s | same frame {same}, one frame off {one}, total {same+one}/{N} | constant shift {fix} | AY {out} | latch writes {sum(p==q for p,q in zip(a,b))}/{len(a)}/{len(b)} | sound commands cmd {[q for q in c if q[0]=='cmd']==[q for q in e if q[0]=='cmd']} {sum(q[0]=='cmd' for q in c)}, rsp {[q for q in c if q[0]=='rsp']==[q for q in e if q[0]=='rsp']} {sum(q[0]=='rsp' for q in c)}",flush=True)
