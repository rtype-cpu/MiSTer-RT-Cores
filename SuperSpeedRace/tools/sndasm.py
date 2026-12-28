#!/usr/bin/env python3
"""sndasm.py: writes rtl/sound_prog.hex, sound_mc.hex and sound_init.hex.

The sound board as a list of sums, one list a sample (192 kHz). Every part value is from the schematic.
A statement is  destination = clamp(sum of factor * (a - b)), a term or the write can depend on a flag.
The assembler puts the statements in an order that keeps the pipeline of sound.sv busy."""
import math,os,numpy as np
HERE=os.path.dirname(os.path.abspath(__file__)); RTL=os.path.join(HERE,'..','rtl')
CLKS=298; T=CLKS/57272727.0; LAT=8          # clocks from reading a term to its sum being readable
D=.55; DD=.43; VCC=5.0; VH=float(os.environ.get('VH','5.0')); I5=VCC-D; RVOL=50e3
FL=['one','p0','p1','p2','p3','hi','lo','boom','off','skid','crash','sil','nz']+['f%d'%i for i in range(3)]
REG={'0':0,'1':1,'eng':2}; FLG={n:i for i,n in enumerate(FL)}; INIT={}
ST=[]
def reg(n):
    if n not in REG: REG[n]=len(REG)
    return REG[n]
def flg(n):
    if n not in FLG: FLG[n]=len(FLG)
    return FLG[n]
def S(dst,terms,clamp=0,w=None,flag=False,lut=False):
    ST.append(dict(dst=dst,terms=[(t if len(t)==4 else t+(None,)) for t in terms],clamp=clamp,w=w,flag=flag,lut=lut))
def F(name,terms,w=None): S(name,terms,w=w,flag=True)        # flag = sum > 0
V5,V12=1,2

S('eng',[(1,'vi','ctl')],lut=True)
# speed: C1_3, then the inertia (C18) and the gear (C1_4)
R=[2.2e6,1e6,470e3,240e3]; k=T/.1
S('vs',[(1,'vs','0'),(-k,'vs','0'),(k*(D+1e5*(I5/470e3+sum((.05-D)/r for r in R))),'1','0')]+[(k*1e5*(VH-.05)/r,'1','0','p%d'%i) for i,r in enumerate(R)],V5)
F('fd',[(1,'vc','vs'),(-.55,'1','0')])
k=T/22e-6
S('vc',[(1,'vc','0'),(k/47e3,'vs','vc'),(-k/560e3,'vc','0'),(k/560e3*D,'1','0'),(k/10e3,'vs','vc','fd'),(k/10e3*.55,'1','0','fd'),(-k/570,'vc','0','off')])
F('fv',[(1,'vc','0'),(-D,'1','0')])
S('e',[(1,'vc','0','fv'),(-D,'1','0','fv'),(560e3*(I5/4.7e6-I5/2.7e6),'1','0')])
F('fg',[(1,'e','0'),(1,'c19','0'),(-DD,'1','0')])
S('V',[(1,'e','0'),(D+DD,'1','0')],V5)
S('V',[(.5,'e','0'),(.5,'c19','0'),(.5,'e','0','!fg'),(.5,'c19','0','!fg'),(D,'1','0'),(.5*DD,'1','0','fg')],V5,w='hi')
k=T/2.2e-6
S('c19',[(1,'c19','0'),(k/560e3,'V','c19','hi'),(-k/560e3*D,'1','0','hi'),(-k/10e3,'c19','0','lo')])
F('fs',[(1,'V','0'),(-D,'1','0')])
S('s',[(1,'V','0','fs'),(-D,'1','0','fs')])
for n,ra,rb,c in ((1,560e3,270e3,.022e-6),(2,300e3,150e3,.01e-6),(3,220e3,100e3,.01e-6)):
    v='v%d'%n; u='up%d'%n
    S(v,[(1,v,'0'),(-T/c/ra,'s','0'),(T/c/rb,'s','0',u)])
    F(u,[(2.96,'1','0'),(-1,v,'0')],w=u)
    F(u,[(1.304,'1','0'),(-1,v,'0')],w='!'+u)
# engine: both oscillators through diodes to the MC3340, its level swings with the third
F('fm',[(1,'v1','v2')])
S('vi',[(1,'v1','vin0','fm'),(1,'v2','vin0','!fm'),(-.6,'1','0')])
F('fb',[(1,'vi','0'),(-.3,'1','0')])
S('vin0',[(1,'vin0','0'),(T/(20e3*10e-6),'vi','0'),(T/(300*10e-6),'vi','0','fb'),(-.3*T/(300*10e-6),'1','0','fb')])
F('fc',[(4.4,'1','0'),(-1,'ctl','0')],w='off')
F('fc',[(-1,'1','0')],w='!off')
k=T/10e-6
S('ctl',[(1,'ctl','0'),(1,'v3','o3p'),(-k*614e-6,'ctl','0'),(k*614e-6*1.567,'1','0'),(k/470*4.4,'1','0','fc'),(-k/470,'ctl','0','fc')])
S('o3p',[(1,'v3','0')])
# noise amplifier H2_1
S('ni',[(12,'1','0','nz'),(-1,'c1','0'),(-1,'nn','0')])
S('c1',[(1,'c1','0'),(T/(680e3*10e-6),'ni','0')])
k=T/6800e-12
S('nn',[(1,'nn','0'),(k/680e3,'ni','0'),(-k/10e3,'nn','0'),(k/10e3*D,'1','0'),(k/270e3,'no','nn')])
k=T/220e-12
S('no',[(1,'no','0'),(k*(I5/820e3+D/10e3),'1','0'),(-k/10e3,'nn','0')],V5)
# band-pass round a current-input amplifier: n node, o output, q charge of the capacitor to the input
def BP(p,inp,gn,rf,ip,c,A):
    n,o,q,dq,g,t=[p+x for x in ('n','o','q','dq','g','t')]; fH,fl,fq=[p+x for x in ('FH','FL','FQ')]; k=T/c
    S(dq,[(k*(ip+D/rf),'1','0'),(-k/rf,o,'0')])
    F(fH,[(1,q,n)])
    S(g,[(k*f,a,b,cd) for f,a,b,cd in inp]+sum([[(-k*y,n,'0',cd),(-k*y,dq,'0',cd)] for y,cd in gn],[]))
    S(p+'oo',[(1,o,'0'),(2,dq,'0','!'+fH),(-1,g,'0','!'+fH)])
    F(fH,[(1,p+'oo','0'),(-4.5,'1','0')],w='!'+fH)
    F(fl,[(.03,'1','0'),(-1,p+'oo','0')])
    S(t,[(1,p+'oo','0')],V5)
    S(n,[(1,n,'0'),(1,dq,'0'),(-1/A,t,o),(1+1/A,t,o,fH),(-2,dq,'0',fH),(1,g,'0',fH),(.5+1/A,t,o,fl),(.5,g,'0',fl),(-1,dq,'0',fl)])
    S(q,[(1,q,'0',fH),(1,dq,'0',fH),(1,n,'0','!'+fH)])
    F(fq,[(1,n,q)])
    S(q,[(1,n,'0')],w=fq)
    S(o,[(1,t,'0')])
# skid: H2_3 and J1_2
BP('k',[(1/39e3,'no','0',None),(1/62e3,'vj','0',None)],[(1/62.+1/39e3+1/62e3,None)],39e3,I5/82e3,.1e-6,2000.)
S('i9',[(1,'ko','c25','skid'),(-D,'1','0','skid')])
S('c25',[(1,'c25','0'),(T/(39e3*.1e-6),'i9','0')])
S('vj',[(D+120e3*I5/240e3,'1','0'),(-120/39.,'i9','0')],V12)
# crash noise: H2_2
S('w',[(1,'no','c4'),(-1,'cx','0')])
S('c4',[(1,'c4','0'),(T/(1.5e3*.022e-6),'w','0')])
k=T/.01e-6
S('cx',[(1,'cx','0'),(k/1.5e3,'w','0'),(-k/15e3,'cx','0'),(k/15e3*D,'1','0'),(k/150e3,'co','cx')])
k=T/.001e-6
S('co',[(1,'co','0'),(k*(I5/2.7e6+D/15e3),'1','0'),(-k/15e3,'cx','0')],V5)
# boom: H2_4
BP('b',[(1/20e3,'no','c5','boom')],[(1/1e3,None),(1/20e3,'boom')],1.5e6,I5/3.3e6,.1e-6,2500.)
k=T/10e-6
S('c5',[(1,'c5','0'),(-k/10e3,'c5','0'),(k/20e3,'no','c5','boom'),(-k/20e3,'bn','0','boom')])
# mixer J1_4, J1_1; volume control at its loudest
S('fx',[(1/12.,'bo','c20'),(-D/12,'1','0'),(1/3.,'vj','c20','skid'),(-D/3,'1','0','skid'),(1/150.,'co','c20','crash'),(-D/150,'1','0','crash')])
S('c20',[(1,'c20','0'),(T/(1e-6*1e3),'fx','0')])
S('en',[(1,'eng','c21'),(-D,'1','0')])
S('c21',[(1,'c21','0'),(T/(33e3*10e-6),'en','0')])
rp=1/(1/100e3+1/RVOL); IB=51.6e-6
S('a',[(rp*IB+D,'1','0'),(-rp/1e3,'fx','0'),(-rp/33e3,'en','0'),(rp/RVOL,'c23','0'),(-rp*385e-6,'1','0','sil')],V12)
S('c23',[(1,'c23','0'),(T/(RVOL*10e-6),'a','c23'),(-D*T/(RVOL*10e-6),'1','0')])
S('w24',[(1,'a','c24'),(-D,'1','0')])
S('c24',[(1,'c24','0'),(T/(100e3*.1e-6),'w24','0')])
S('out',[(D+100e3*IB,'1','0'),(-1,'w24','0'),(-38.5,'1','0','sil')],V12)
S('dc',[(1,'dc','0'),(T*2*math.pi*1.6,'out','dc')])
S('ac',[(1,'out','dc')])

INIT.update({'1':1.,'eng':2.26,'vs':1.,'vc':1.,'V':1.,'v1':1.5,'v2':1.6,'v3':1.5,'o3p':1.5,'vin0':1.6,'ctl':1.57,'c1':5.45,'nn':D,'no':2.,
 'ko':2.67,'c25':2.1,'vj':2.77,'cx':D,'co':2.,'c4':1.5,'bo':2.57,'c20':2.02,'c21':1.7,'c23':1.7,'a':2.3,'c24':1.7,'out':5.7,'dc':5.7})

# ---------------------------------------------------------------- order: list scheduling
def deps(s):
    rd=set(); 
    for f,a,b,c in s['terms']:
        rd|={'r'+a,'r'+b}
        if c: rd.add('f'+c.strip('!'))
    if s['w']: rd.add('f'+s['w'].strip('!'))
    return rd,{('f' if s['flag'] else 'r')+s['dst']}
N=len(ST); rd=[];wr=[]
for s in ST: a,b=deps(s); rd.append(a); wr.append(b)
pred=[[(j,wr[j]&rd[i] or wr[j]&wr[i]) for j in range(i) if (wr[j]&rd[i]) or (wr[j]&wr[i]) or (rd[j]&wr[i])] for i in range(N)]
crit=[0]*N
succ=[[] for _ in range(N)]
for i in range(N):
    for j,x in pred[i]: succ[j].append((i,x))
for i in range(N-1,-1,-1): crit[i]=len(ST[i]['terms'])+max([crit[j]+(LAT if x else 0) for j,x in succ[i]] or [0])
done={}; t=0; prog=[]; left=set(range(N))
LUTLAT=20
while left:
    rdy=[]
    for i in left:
        if any(j in left for j,x in pred[i]): continue
        rdy.append((max([(done[j]+((LUTLAT if ST[j]['lut'] else LAT) if x else 1)) for j,x in pred[i]] or [0]),i))
    now=[(crit[i],i) for e,i in rdy if e<=t]
    if not now: prog.append(None); t+=1; continue
    i=max(now)[1]; left.discard(i); s=ST[i]
    for m,(f,a,b,c) in enumerate(s['terms']): prog.append((s,m,f,a,b,c)); t+=1
    done[i]=t-1
assert len(prog)<=CLKS-LAT-2,len(prog)
# ---------------------------------------------------------------- coding
def enc(f):
    if f==0: return 0,0
    sh=0
    while abs(f)*2<1 and sh<63: f*=2; sh+=1
    while abs(f)>=1: f/=2; sh-=1
    m=int(round(f*131072)); 
    if m==131072: m=131071
    return m&0x3ffff, sh+8        # value = m/2^17 * 2^-(sh field - 8)
for s in ST:
    for f,a,b,c in s['terms']: reg(a);reg(b);c and flg(c.strip('!'))
    flg(s['dst']) if s['flag'] else reg(s['dst'])
assert len(REG)<=64 and len(FLG)<=64,(len(REG),len(FLG))
def cond(c): return 0 if c is None else (FLG[c.strip('!')]|(64 if c[0]=='!' else 0))
words=[]
for p in prog:
    if p is None: words.append(0); continue
    s,m,f,a,b,c=p; mm,sh=enc(f); last=m==len(s['terms'])-1
    dst=FLG[s['dst']] if s['flag'] else REG[s['dst']]
    w=0
    for v,n in ((s['lut'],1),(m==0,1),(last and not s['lut'],1),(s['flag'],1),(s['clamp'],2),(dst,6),(cond(s['w']),7),(cond(c),7),(sh,6),(mm,18),(REG[a],6),(REG[b],6)): w=w<<n|int(v)
    words.append(w)
words+= [0]*(512-len(words))
open(os.path.join(RTL,'sound_prog.hex'),'w').write('\n'.join('%016x'%w for w in words)+'\n')
ini=[0]*64
for n,v in INIT.items(): ini[REG[n]]=int(round(v*2**28))&(2**36-1)
open(os.path.join(RTL,'sound_init.hex'),'w').write('\n'.join('%09x'%w for w in ini)+'\n')
MC=np.loadtxt(os.path.join(HERE,'mc3340.txt')); MC=np.minimum(MC,4.999)
# above 0.34 V the input itself takes the current
from_col=lambda j,i: MC[j,i]
top=(0.34+1.5)*32; ti=int(top); tv=MC[:,ti]*(1-(top-ti))+MC[:,ti+1]*(top-ti)
for i in range(ti+1,64): MC[:,i]=tv
open(os.path.join(RTL,'sound_mc.hex'),'w').write('\n'.join('%04x'%int(round(v*8192)) for v in MC.reshape(-1))+'\n')
print('statements',N,'terms',sum(len(s['terms']) for s in ST),'program',len(prog),'registers',len(REG),'flags',len(FLG),'out',REG['ac'],{k:FLG[k] for k in FL if k!='one' and k[0]!='f'})
