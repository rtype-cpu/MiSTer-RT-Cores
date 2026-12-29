"""pitch.py dir prefix clock : finds stretches where one tone channel plays alone and compares its pitch with clock / 16 / period"""
import sys,numpy as np
d,p,clk=sys.argv[1],sys.argv[2],float(sys.argv[3])
a=np.fromfile(f'{d}/{p}.s16',np.int16).astype(float)
R=[[0]*16,[0]*16]; sel=[0,0]; ev=[]
for l in open(f'{d}/{p}.log'):
    w=l.split()
    if len(w)<4 or w[1] not in('ay1','ay2'): continue
    c=int(w[1][2])-1
    if int(w[2],16)&1==0: sel[c]=int(w[3],16)&15
    else:
        R[c][sel[c]]=int(w[3],16)
        on=[]
        for k in 0,1:
            for ch in range(3):
                v=R[k][8+ch]&31
                if v and not(R[k][7]>>ch&1): on.append((k,ch,R[k][2*ch]|(R[k][2*ch+1]&15)<<8))
                if v and not(R[k][7]>>(ch+3)&1): on.append(('noise',0,0))
        ev.append((int(w[0])/18.432e6,tuple(on)))
seg=[];s=ev[0]
for e in ev[1:]:
    if e[1]!=s[1]:
        if len(s[1])>=1 and e[0]-s[0]>.045 and all(x[0]!='noise' and x[2] for x in s[1]): seg.append((s[0],e[0],s[1]))
        s=e
r=[]
for t0,t1,on in seg[:400]:
    x=a[int((t0+.004)*48000):int((t1-.002)*48000)]
    if len(x)<1800: continue
    x=(x-x.mean())*np.hanning(len(x)); f=np.abs(np.fft.rfft(x,1<<17)); fr=np.fft.rfftfreq(1<<17,1/48000)
    for o in on:
        want=clk/16/o[2]
        if not 60<want<4000: continue
        w=(fr>want*.95)&(fr<want*1.05); got=fr[w][f[w].argmax()]; r.append(1200*np.log2(got/want))
r=np.array(r); print(d,p,'notes',len(r),'median error %.1f cents, 80%% within %.1f'%(np.median(r),np.percentile(abs(r),80)) if len(r) else '')
