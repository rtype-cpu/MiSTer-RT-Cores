# cmpsnd.py <core audio.raw> <mame wav> <channel> <end time of the core run, s> [window ms]: 48 kHz both; best shift, gain and correlation per piece
import sys,wave,numpy as np
c=np.fromfile(sys.argv[1],'<i2').astype(float); w=wave.open(sys.argv[2]); m=np.frombuffer(w.readframes(w.getnframes()),'<i2').reshape(-1,4)[:,int(sys.argv[3])].astype(float)
t0=float(sys.argv[4])-len(c)/48000; W=int(float(sys.argv[5] if len(sys.argv)>5 else 100)*48)
print('start',t0,'peaks core',abs(c).max(),'mame',abs(m).max(), 'mean',c.mean(),m.mean())
R=2400; res=[]
for i in range(0,len(c)-W,W):
    a=c[i:i+W]-c[i:i+W].mean(); p=int(i+t0*48000)
    if a.std()<100 or p<R or p+W+R>len(m): continue
    b=m[p-R:p+W+R]; n=len(b)+W; x=np.fft.irfft(np.fft.rfft(b,n)*np.conj(np.fft.rfft(a,n)),n)[:2*R+1]
    s1=np.cumsum(np.r_[0,b]); s2=np.cumsum(np.r_[0,b*b]); v=(s2[W:]-s2[:-W])-(s1[W:]-s1[:-W])**2/W
    r=x/np.sqrt(np.maximum(v[:2*R+1],1))/np.sqrt((a*a).sum()); k=int(r.argmax()); res.append((i/48000+t0,(k-R)/48,r[k],np.sqrt((a*a).sum()/max(v[k],1))))
for q in res[:int(sys.argv[6]) if len(sys.argv)>6 else 40]: print('%.3f s shift %.2f ms r %.4f gain %.3f'%q)
r=np.array([q[2] for q in res]); print(len(r),'pieces, median r',np.median(r),'lowest',r.min(),'median gain',np.median([q[3] for q in res]))
