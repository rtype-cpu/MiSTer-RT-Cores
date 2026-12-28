#!/usr/bin/env python3
"""snd.py mame.wav core.pcm : loudness and spectrum in windows of 0.1 s of both, 48 kHz"""
import sys,wave,numpy as np
w=wave.open(sys.argv[1]); a=np.frombuffer(w.readframes(w.getnframes()),np.int16).reshape(-1,w.getnchannels())[:,0].astype(float); print('MAME rate',w.getframerate(),len(a))
b=np.fromfile(sys.argv[2],np.int16).astype(float); N=4800
n=min(len(a),len(b))//N; F=[(20,150),(150,400),(400,1000),(1000,2500),(2500,6000),(6000,16000)]
f=np.fft.rfftfreq(N,1/48000.)
def an(x): 
    r=[]
    for i in range(n):
        s=np.abs(np.fft.rfft(x[i*N:i*N+N]*np.hanning(N)))**2; r.append([s[(f>=l)&(f<h)].sum() for l,h in F]+[np.sqrt((x[i*N:i*N+N]**2).mean()),f[1+s[1:].argmax()]])
    return np.array(r)
A,B=an(a),an(b); on=(A[:,6]>100)|(B[:,6]>100)
print('windows',n,'with sound',on.sum()); print('loudness MAME %.0f core %.0f ratio %.3f, correlation over time %.3f'%(A[on,6].mean(),B[on,6].mean(),B[on,6].mean()/A[on,6].mean(),np.corrcoef(A[on,6],B[on,6])[0,1]))
for k,(l,h) in enumerate(F): print('%5d-%5d Hz: core/MAME %.2f dB'%(l,h,10*np.log10(B[on,k].sum()/max(1,A[on,k].sum()))))
q=on&(A[:,6]>300); print('strongest tone within 3 %%: %.1f %% of the windows'%(100*(np.abs(A[q,7]-B[q,7])<np.maximum(12,.03*A[q,7])).mean()))
if len(sys.argv)>3:
    for i in np.nonzero(on)[0][:int(sys.argv[3])]: print(i/10,'%.0f/%.0f  %.0f/%.0f Hz'%(A[i,6],B[i,6],A[i,7],B[i,7]))
