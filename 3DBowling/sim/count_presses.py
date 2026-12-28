# count_presses.py <results> <scripts>: how often each press of a start button was taken
import sys,re,glob,os
res,play=sys.argv[1:3]
tot={}
for f in sorted(glob.glob(res+'/**/press_start*.txt',recursive=True)):
    n=os.path.basename(f)[:-4]; pr=[];rel=None
    s=[l.split() for l in open(f'{play}/own_{n}.txt') if len(l.split())==3]
    resets=[int(a) for a,b,c in s if b=='reset' and c=='1']
    p=[(int(a),b) for a,b,c in s if 'start' in b and c=='1']; r=[int(a) for a,b,c in s if 'start' in b and c=='0']
    t=[(int(l.split()[0]),l.split(':',1)[1].strip()) for l in open(f) if 'takes Start' in l]
    look=[int(l.split()[0]) for l in open(f) if 'looks at Start' in l]
    for i,((a,b),e) in enumerate(zip(p,r)):
        end=resets[i+1] if i+1<len(resets) else 10**9
        h=[x for x in t if resets[i]<=x[0]<end]; lk=[x for x in look if resets[i]<=x<end]
        k=re.sub(r'_\d$','',n); d=tot.setdefault(k,dict(presses=0,one=0,none=0,more=0,early=0,kind=set(),hold=[],lat=[],page=[]))
        d['presses']+=1; d['hold'].append(e-a); d[{0:'none',1:'one'}.get(len(h),'more')]+=1
        if lk: d['page'].append(lk[0]-(resets[i]+700))
        if h: d['kind'].add(h[0][1]); d['lat'].append(h[0][0]-a)
for k,d in tot.items():
    print(k,{x:d[x] for x in('presses','one','none','more','kind')},'hold',min(d['hold']),max(d['hold']),'latency',min(d['lat'] or[0]),max(d['lat'] or [0]),'page after coin',min(d['page'] or[0]),max(d['page'] or[0]))
