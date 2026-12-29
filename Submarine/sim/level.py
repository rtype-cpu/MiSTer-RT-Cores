"""level.py dir [seconds] : loudness and spectrum of the sound against MAME's, 85 ms blocks, MAME test mode"""
import sys,wave,numpy as np
d=sys.argv[1];w=wave.open(f'{d}/m.wav');c=w.getnchannels();m=np.frombuffer(w.readframes(w.getnframes()),'<i2')[::c].astype(float)
t=np.fromfile(f'{d}/t.s16','<i2').astype(float)
if len(sys.argv)>2: t=t[:int(float(sys.argv[2])*48000)]
n=4096;H=np.hanning(n);e=lambda a,s=480:np.array([np.ptp(a[i:i+s]) for i in range(0,len(a)-s,s)])
def blk(a): return [np.abs(np.fft.rfft((x-x.mean())*H))[4:] for x in(a[i:i+n] for i in range(0,len(a)-n,n))]
em,et=e(m)[:len(t)//480-60],e(t)
lag=max(range(-30,31),key=lambda k:np.corrcoef(em[60:-60],np.roll(et,-k)[60:len(em)-60])[0,1])*480
best=None
for L in range(lag-480,lag+481,60):          # the finer part
    a=t[max(0,L):];b=m[max(0,-L):];k=min(len(a),len(b));s=np.mean([p@q/np.sqrt((p@p)*(q@q)+1) for p,q in list(zip(blk(a[:k]),blk(b[:k])))[::4]])
    if best is None or s>best[0]: best=(s,L)
L=best[1];a=t[max(0,L):];b=m[max(0,-L):];k=min(len(a),len(b));A,B=blk(a[:k]),blk(b[:k])
rms=lambda q:np.sqrt((q*q).sum());ra,rb=np.array([rms(x) for x in A]),np.array([rms(x) for x in B])
on=rb>rb.max()*.003;cor=np.array([p@q/np.sqrt((p@p)*(q@q)+1) for p,q in zip(A,B)])[on];db=20*np.log10((ra[on]+1)/rb[on]);z=np.median(db[rb[on]>np.percentile(rb[on],75)])
print(d,'shift ms',L/48,'blocks',on.sum(),'spectrum median %.3f, 10%% %.3f, lowest %.3f'%(np.median(cor),np.percentile(cor,10),cor.min()),'peak',np.ptp(t))
q=np.percentile(rb[on],[0,20,40,60,80,100]);print(' loudness against MAME in dB, loud blocks = 0; soft to loud:',['%.1f'%(np.median(db[(rb[on]>=q[i])&(rb[on]<=q[i+1])])-z) for i in range(5)],'typical error %.2f'%np.median(abs(db-z)))
