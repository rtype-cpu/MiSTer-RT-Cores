#!/usr/bin/env python3
"""audio.py mame.wav core.wav: spectrum and loudness in blocks of 85 ms, soft and loud ones apart"""
import sys,wave,numpy as np
def rd(f):
    w=wave.open(f);return np.frombuffer(w.readframes(w.getnframes()),'<i2').reshape(-1,w.getnchannels())[:,0].astype(float)
a,b=rd(sys.argv[1]),rd(sys.argv[2]);n=min(len(a),len(b));N=4096;W=np.hanning(N)
# band energies: 24 bands from 60 Hz to 16 kHz
f=np.fft.rfftfreq(N,1/48000);e=np.geomspace(60,16000,25);ix=np.digitize(f,e)
R=[]
for i in range(0,n-N,N):
    x,y=(np.abs(np.fft.rfft(s[i:i+N]*W)) for s in (a,b))
    X,Y=(np.sqrt(np.bincount(ix,v*v,26)[1:25]) for v in (x,y))
    if X.max()<2000:continue                      # silence
    R.append((20*np.log10(np.sqrt((X**2).sum())),20*np.log10(np.sqrt((Y**2).sum())+1),np.corrcoef(X,Y)[0,1]))
R=np.array(R);d=R[:,1]-R[:,0];m=np.median(d);o=np.argsort(R[:,0])
print(f'blocks {len(R)}, core against MAME {m:+.1f} dB, spectrum median {np.median(R[:,2]):.3f}')
for k,t in enumerate(('softest quarter','second','third','loudest quarter')):
    q=o[len(o)*k//4:len(o)*(k+1)//4];print(f'  {t}: {np.median(R[q,0])-R[:,0].max():.0f} dB under the peak, difference from the overall level {np.median(d[q])-m:+.1f} dB, spread {np.percentile(abs(d[q]-m),80):.1f} dB, spectrum {np.median(R[q,2]):.3f}')
