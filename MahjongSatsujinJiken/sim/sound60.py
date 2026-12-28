#!/usr/bin/env python3
"""sound60.py dir from [dir from ...]: 60 s of the core's sound against MAME's: loudness of every second, 7 tone bands, spectrum.
Slow drift below 20 Hz is left out: MAME keeps the constant part of the sample converter, a capacitor removes it on the board."""
import sys, wave, numpy as np
A=sys.argv[1:]
def hp(x):
    F=np.fft.rfft(x); f=np.fft.rfftfreq(len(x),1/48000); F[f<20]=0; return np.fft.irfft(F,len(x))
for d,a in zip(A[::2],A[1::2]):
    a=int(float(a)*48000); w=wave.open(d+'/m.wav'); m=np.frombuffer(w.readframes(1<<30),'<i2').reshape(-1,w.getnchannels())[:,0].astype(float); t=np.fromfile(d+'/t.s16','<i2').astype(float)
    m,t=(hp(x)[a:a+60*48000] for x in (m,t)); g=t.std()/m.std()
    S=48000; k=[(t[i:i+S].std(),m[i:i+S].std()) for i in range(0,len(m)-S+1,S)]; loud=[(x,y) for x,y in k if y>50]
    r=np.array([20*np.log10(x/y) for x,y in loud]); q=np.array([(x,y) for x,y in k if y<=50])
    print(f'== {d} from {a/48000:.0f} s, {len(m)/48000:.0f} s: level {20*np.log10(g):+.2f} dB; seconds with sound {len(r)}: {np.round(r.min(),2)} to {np.round(r.max(),2)} dB, median {np.median(r):.2f}; silent in MAME {len(q)}'+(f', loudest there core {q[:,0].max():.0f} MAME {q[:,1].max():.0f}' if len(q) else ''))
    f=np.fft.rfftfreq(len(m),1/48000); M,T=abs(np.fft.rfft(m))**2,abs(np.fft.rfft(t))**2
    print('  7 bands, against the level:',' '.join(f'{lo}-{2*lo} Hz {10*np.log10(T[(f>=lo)&(f<2*lo)].sum()/M[(f>=lo)&(f<2*lo)].sum())-20*np.log10(g):+.2f}' for lo in (62.5,125,250,500,1000,2000,4000)))
    n=4096; W=np.hanning(n); sp=lambda x:np.mean([abs(np.fft.rfft(x[i:i+n]*W))**2 for i in range(0,len(x)-n,n)],0)
    a1,b1=10*np.log10(sp(t)+1),10*np.log10(sp(m)+1); z=(np.fft.rfftfreq(n,1/48000)<12000); a2=sp(t)[z]; b2=sp(m)[z]
    print(f'  spectrum to 12 kHz: correlation of dB {np.corrcoef(a1[z],b1[z])[0,1]:.4f}, of amplitude {np.corrcoef(np.sqrt(a2),np.sqrt(b2))[0,1]:.4f}')
    c=[]; 
    for i in range(0,len(m)-S,S):
        if m[i:i+S].std()>50:
            X=np.fft.irfft(np.fft.rfft(t[i:i+S],2*S)*np.conj(np.fft.rfft(m[i:i+S],2*S))); X=np.r_[X[:300],X[-300:]]; c.append(X.max()/(t[i:i+S].std()*m[i:i+S].std()*S))
    print(f'  wave form, second by second with its best shift: correlation median {np.median(c):.3f}, lowest {min(c):.3f}')
