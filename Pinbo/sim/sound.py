"""sound.py core.s16 mame.wav [seconds per part]: likeness, gain and delay of the sound, part by part (48 kHz, mono)"""
import sys, wave, numpy as np
c=np.fromfile(sys.argv[1],'<i2').astype(float); w=wave.open(sys.argv[2]); m=np.frombuffer(w.readframes(w.getnframes()),'<i2').astype(float).reshape(-1,w.getnchannels()).mean(1)
def hp(x):                                    # without the slow part (the steady level)
    k=2400; s=np.cumsum(np.r_[0,x]); a=(s[k:]-s[:-k])/k; return x[k//2:k//2+len(a)]-a
c,m=hp(c),hp(m); n=min(len(c),len(m)); L=int(48000*float(sys.argv[3] if len(sys.argv)>3 else .5)); rows=[]
for i in range(2400,n-L-2400,L):
    a=c[i:i+L]; b=m[i-1200:i+L+1200]
    if a.std()<8 and m[i:i+L].std()<8: continue
    N=1<<int(np.ceil(np.log2(len(b)+L))); x=np.fft.irfft(np.fft.rfft(b,N)*np.conj(np.fft.rfft(a,N)),N)[:2401]
    s=np.cumsum(np.r_[0,b*b]); e=np.sqrt((s[L:]-s[:-L])[:2401]); r=x/(e*np.sqrt((a*a).sum())+1e-9); k=int(np.argmax(r))
    rows.append((i/48000,r[k],k-1200,a.std(),b[k:k+L].std()))
for t,r,k,a,b in rows: print(f'{t:6.1f} s  likeness {r:.3f}  delay {k:5d} samples  level core {a:7.0f} MAME {b:7.0f}  ratio {a/max(b,1):.2f}')
r=np.array(rows); print('middle values: likeness %.3f, ratio %.2f'%(np.median(r[:,1]),np.median(r[:,3]/np.maximum(r[:,4],1))) if len(r) else 'silent')
# the spectrum: tones may start at another moment of their wave, so the strength of 60 bands of 1/8 octave from 60 Hz up is compared
def bands(x):
    p=np.abs(np.fft.rfft(x*np.hanning(len(x))))**2; f=np.fft.rfftfreq(len(x),1/48000); e=60*2**(np.arange(61)/7.5)
    return np.array([p[(f>=a)&(f<b)].sum() for a,b in zip(e,e[1:])])
q,z=[],[]
for t,r,k,a,b in rows:
    i=int(round(t*48000)); x=np.sqrt(bands(c[i:i+L])); y=np.sqrt(bands(m[i:i+L])); q.append((x*y).sum()/np.sqrt((x*x).sum()*(y*y).sum())); u=y>.1*y.max(); z.append(20*np.log10((x[u]/y[u])))
g=np.concatenate(z); print('spectrum: likeness middle %.3f, least %.3f; strong bands core/MAME: middle %.1f dB, 10%% to 90%%: %.1f to %.1f dB'%(np.median(q),min(q),np.median(g),*np.percentile(g,[10,90])))
print('largest value: core %d, MAME %d'%(np.abs(np.fromfile(sys.argv[1],'<i2').astype(int)).max(), np.abs(np.frombuffer(wave.open(sys.argv[2]).readframes(10**9),'<i2').astype(int)).max()))
