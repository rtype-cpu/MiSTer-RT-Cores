# cmpsound.py <MAME wav> <core raw>: wave form against wave form, both sound chips at MAME's clock; MAME's is upside down as a whole
import numpy as np,wave,sys
w=wave.open(sys.argv[1]); a=np.frombuffer(w.readframes(w.getnframes()),'<i2').reshape(-1,w.getnchannels()).astype(float).mean(1)
c=-np.fromfile(sys.argv[2],'<i2').astype(float); n=min(len(a),len(c)); a=a[:n]; c=c[:n]
def band(x):
    X=np.fft.rfft(x); f=np.fft.rfftfreq(n,1/48000); X[(f<100)|(f>8000)]=0; return np.fft.irfft(X,n)
a=band(a); c=band(c)/.778; N=4800; rs=[]; bad=[]; lag=[]; ga=[]; mute=0; one=[]
for i in range(N,n-2*N,N):
    A=a[i:i+N]; L=c[i:i+N]
    if A.std()<30 and L.std()<30: mute+=1; continue
    if A.std()<30 or L.std()<30: one.append((round(i/48000,2),round(A.std()),round(L.std()))); continue
    M=8192*2; R=np.fft.irfft(np.fft.rfft(c[i-480:i+N+480],M)*np.conj(np.fft.rfft(A,M)),M)[:961]
    k=478; # fixed: two samples
    B=c[i-480+k:i-480+k+N]; r=np.dot(A,B)/np.sqrt(np.dot(A,A)*np.dot(B,B))
    rs.append(r); lag.append((k-480)/48); ga.append(B.std()/A.std())
    if r<.9: bad.append((round(i/48000,1),round(r,2),round((k-480)/48,2)))
rs=np.array(rs); print(len(rs),'pieces of 0.1 s with sound,',mute,'silent in both,',len(one),'in one only',one[:9])
print('same wave form (over 0.9):',(rs>.9).sum(),' over 0.98:',(rs>.98).sum(),'median',np.median(rs).round(4),'lowest',rs.min().round(3),'lag ms',np.percentile(lag,[0,5,50,95,100]).round(3),'level',np.percentile(ga,[0,5,50,95,100]).round(3)); print(bad[:40])
