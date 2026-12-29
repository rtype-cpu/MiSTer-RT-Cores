"""The sign of every switch in every set, in MAME and in the core. A switch passes when the sign tells its values apart and both agree."""
import numpy as np,os
R='route16 route16a route16b route16c route16d route16bl routex routexa'.split()
S='speakres speakresb stratvox stratvoxa stratvoxb spacecho spacecho2 speakhlp'.split()
def ram(k,n,fr,every):
    p=f'work/{k}/{n}'+('_x' if k=='so' else '')+'/run.ram'
    if not os.path.exists(p): return None
    a=np.fromfile(p,np.uint8); a=a[:len(a)//0x8406*0x8406].reshape(-1,0x8406); i=fr//every-1
    return a[i,4:] if i<len(a) else None
def allr(k,n):
    p=f'work/{k}/{n}'+('_x' if k=='so' else '')+'/run.ram'
    if not os.path.exists(p): return None
    a=np.fromfile(p,np.uint8); return a[:len(a)//0x8406*0x8406].reshape(-1,0x8406)[:,4:]
def snd(k,n,t):
    p=f'work/{k}/{n}'+('_x' if k=='so' else '')+'/writes.log'
    if not os.path.exists(p): return None
    r=[l.split() for l in open(p)]; return [tuple(x[1:3]) for x in r if len(x)>=3 and x[1] in 'adv' and float(x[0])<t]
miss=0; ok=0; tot=0
def row(s,sw,f):
    global ok,tot,miss
    m,c=f('mo'),f('so'); tot+=1
    if c is None or any(x is None for x in c): print(s,sw,'WAITS',m); miss+=1; return
    apart=len(set(map(str,m)))>1; good=m==c and apart; ok+=good; print(s,sw,'ok' if good else 'FAIL',m,'' if m==c else c)
g=lambda k,n,fr,a,e=20:(lambda r:None if r is None else int(r[a]))(ram(k,n,fr,e))
for s in R:
    row(s,'lives (406a,406b at 540)',lambda k:[None if r is None else (int(r[0x6a]),int(r[0x6b])) for r in (ram(k,f'{"P" if s!="route16" or 1 else ""}_{s}',540,60) if os.path.exists(f'work/{k}/P_{s}'+('_x' if k=='so' else '')) else ram(k,f'T_{s}',540,60),ram(k,f'X_{s}_L5',540,60 if k=='mo' else 20))])
    row(s,'credits after two coins (4020)',lambda k:[g(k,f'W_{s}_{d}',780,0x20) for d in 'A0 A8 B0 B8'.split()])
    row(s,'flip (latch 1 bit 5)',lambda k:[g(k,f'W_{s}_{d}',160,0x8401) for d in ('A0','E0')])
    def demo(k):
        r=[snd(k,f'X_{s}_{d}',28.6) for d in ('20','A0')]; return [None if x is None else (len(x),hash(tuple(x))%9999) for x in r]
    row(s,'demo sounds (writes)',demo)
for s in S:
    sp=s.startswith('speakres')
    row(s,'lives (4099 at 900)',lambda k:[g(k,f'W_{s}_{d}',900,0x99) for d in (('20','21','22','23') if sp else ('20','21'))])
    row(s,'flip (latch 1 bit 5)',lambda k:[g(k,f'W_{s}_{d}',160,0x8401) for d in ('20','60')])
    row(s,'attackers (4124 at waves 2,3,4)',lambda k:[tuple(g(k,f'Y_{s}_{d}',f,0x124) for f in (920,1200,1500)) if g(k,f'Y_{s}_{d}',1500,0) is not None else None for d in ('20','24','28','2C')])
    if sp: row(s,'bonus life (4028 at 6000, 9000)',lambda k:[(g(k,f"B_{s}_{d}",1080,0x28),g(k,f'B_{s}_{d}',1500,0x28)) if g(k,f'B_{s}_{d}',1500,0) is not None else None for d in ('20','30')])
    else:
        for sw,d2 in (('replenish','22'),('kidnapping','30')):
            row(s,sw+' (RAM and bitmaps at 900)',lambda k:[None if r is None else (int(np.dot(r[:0x8400].astype(int),np.arange(0x8400)%251))) for r in (ram(k,f'W_{s}_{d}',900,20) for d in ('20',d2))])
    n,t=(('Z',154.6) if sp else ('X',22.6))
    def demo(k):
        r=[snd(k,f'{n}_{s}_{d}',t) for d in ('20','A0')]; return [None if x is None else (len(x),hash(tuple(x))%9999) for x in r]
    row(s,'demo voices (writes)',demo)
for s in R+S:
    row(s,'cabinet (frames with the picture turned, T_)',lambda k:[None if allr(k,f'T_{s}') is None else int((allr(k,f'T_{s}')[:60,0x8401]>>5&1).sum()),None if allr(k,f'U_{s}') is None else int((allr(k,f'U_{s}')[:,0x8401]>>5&1).sum())])
print(ok,'of',tot,'ok,',miss,'wait')
