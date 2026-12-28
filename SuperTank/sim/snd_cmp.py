# snd_cmp.py mame.wav core.pcm seconds : loudness each second, 7 tone bands, likeness of the spectrum
import sys,wave,numpy as np
w=wave.open(sys.argv[1]);N=int(sys.argv[3])*48000
a=np.frombuffer(w.readframes(N),'<i2').reshape(-1,w.getnchannels())[:,0].astype(float)
k=int(sys.argv[4]) if len(sys.argv)>4 else 1   # core file has k times 48 kHz
b=np.fromfile(sys.argv[2],'<i2')[:N*k].astype(float);b=b[:len(b)//k*k]
if k>1: # down to 48 kHz with a sharp filter
    f=np.fft.rfft(b);b=np.fft.irfft(f[:len(b)//k//2+1],len(b)//k)/k
n=min(len(a),len(b));a,b=a[:n],b[:n]
def hp(x): # one pole high pass at 20 Hz, takes the resting level away
    k=2*np.pi*20/48000;f=np.fft.rfft(x);fr=np.fft.rfftfreq(len(x),1/48000);return np.fft.irfft(f*(1j*fr/(1j*fr+20)),len(x))
a,b=hp(a),hp(b)
z=np.fft.irfft(np.fft.rfft(a)*np.conj(np.fft.rfft(b)),n);z[2400:-2400]=0;o=int(z.argmax());o-=n*(o>n//2)
print('core moved by %.2f ms to line up'%(o/48));b=np.roll(b,o)
S=60 if n>=60*47990 else n//48000;Q=n//S
rms=lambda x:np.sqrt((x[:S*Q].reshape(S,-1)**2).mean(1))
la,lb=rms(a),rms(b);on=la>20
g=np.exp(np.mean(np.log(lb[on]/la[on])));d=20*np.log10(lb[on]/la[on]/g)
print('seconds',S,'with sound: mame',int(on.sum()),'core',int((lb>20*g).sum()),'same seconds',bool(((lb>20*g)==on).all()))
print('core level against mame %.2f dB; each second after that: worst %+.2f dB, mean size %.2f dB'%(20*np.log10(g),d[np.abs(d).argmax()],np.abs(d).mean()))
print('per second dB',' '.join('%+.1f'%x for x in d))
b/=g
E_=[63,125,250,500,1000,2000,4000,8000,16000][1:];E_=[60]+E_[1:]
W=4096;h=np.hanning(W);fr=np.fft.rfftfreq(W,1/48000)
def sp(x): return np.abs(np.fft.rfft(x[:len(x)//W*W].reshape(-1,W)*h,axis=1))**2
def bands(P,e): return np.array([P[:,(fr>=lo)&(fr<hi)].sum(1) for lo,hi in zip(e,e[1:])]).T
A,B=sp(a),sp(b)
print('bands Hz',list(zip(E_,E_[1:])))
x,y=bands(A,E_).sum(0),bands(B,E_).sum(0);print('band difference dB',' '.join('%+.2f'%v for v in 10*np.log10(y/x)),' share of mame %',' '.join('%.1f'%v for v in 100*x/x.sum()))
e=60*2**(np.arange(25)/3)
q=(A.sum(1)>A.sum(1).max()*1e-5)
def like(P,Q): 
    p,r=np.log(bands(P,e)[q]+1e4),np.log(bands(Q,e)[q]+1e4);p-=p.mean(1)[:,None];r-=r.mean(1)[:,None]
    return (p*r).sum(1)/np.sqrt((p*p).sum(1)*(r*r).sum(1))
c=like(A,B);print('likeness of 1/3 octave spectra, %d windows of 85 ms: median %.4f, lowest tenth %.4f'%(len(c),np.median(c),np.percentile(c,10)))
m=np.log(A.sum(0)+1);k=np.log(B.sum(0)+1);R=(fr>60)&(fr<16000);print('likeness of the whole 60 s spectrum %.4f'%np.corrcoef(m[R],k[R])[0,1])
for ms in (2,10):
    s=48*ms;c=like(sp(a[:-s]),sp(a[s:])) if False else None
a2=np.roll(a,480);c=like(A,sp(a2));print('mame against itself 10 ms later: median %.4f, lowest tenth %.4f'%(np.median(c),np.percentile(c,10)))
if len(sys.argv)>5: # register log of the core: windows with and without the noise generator
    reg=[0]*16;ev=[]
    for l in open(sys.argv[5]):
        _,r,v,t=l.split();r=int(r,16)&15;reg[r]=int(v,16)
        ev.append((int(t)/20.79e6,any(not reg[7]>>(3+i)&1 and reg[8+i]&31 for i in range(3))))
    T=np.array([e_[0] for e_ in ev]);V=np.array([e_[1] for e_ in ev]);ns=[]
    for i in np.nonzero(q)[0]:
        t0,t1=i*W/48000,(i+1)*W/48000;j=np.searchsorted(T,t0)-1;k2=np.searchsorted(T,t1)
        ns.append(V[max(j,0):k2].any())
    ns=np.array(ns);c=like(A,B)
    for nm,sel in(('tones only',~ns),('with noise',ns)): print('%s: %d windows, median %.4f, lowest tenth %.4f'%(nm,sel.sum(),np.median(c[sel]) if sel.any() else 0,np.percentile(c[sel],10) if sel.any() else 0))
