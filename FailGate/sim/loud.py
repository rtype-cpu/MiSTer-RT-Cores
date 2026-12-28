import numpy as np, wave, sys
for n in sys.argv[1:]:
    w=wave.open(f"out/{n}/m.wav"); y=np.frombuffer(w.readframes(w.getnframes()),"<i2").reshape(-1,w.getnchannels())[:,0].astype(float); x=np.fromfile(f"out/{n}/t.s16","<i2").astype(float)
    m=min(len(x),len(y)); S=m//48000; x,y=x[:S*48000],y[:S*48000]; rm=lambda q:np.sqrt((q-q.mean())**2).mean() if 0 else np.sqrt(((q-q.mean())**2).mean())
    db=[]; sp=[]; quiet=0
    for s in range(S):
        a,b=x[s*48000:s*48000+48000],y[s*48000:s*48000+48000]
        if rm(b)<30 or rm(a)<30: quiet+=1; db.append(None if abs(rm(a)-rm(b))<30 else 99); sp.append(None); continue
        db.append(20*np.log10(rm(a)/rm(b)))
        P=lambda q:np.abs(np.fft.rfft((q[:45056].reshape(-1,4096))*np.hanning(4096)))[:,2:1024].mean(0)
        p,q=P(a),P(b); sp.append(float((p*q).sum()/np.sqrt((p*p).sum()*(q*q).sum())))
    d=np.array([v for v in db if v is not None]); c=np.array([v for v in sp if v is not None])
    P=lambda q:(np.abs(np.fft.rfft(q[:len(q)//4096*4096].reshape(-1,4096)*np.hanning(4096)))**2).mean(0); p,q=P(x),P(y); f=np.fft.rfftfreq(4096,1/48000)
    print(n,f"{S} s, {quiet} silent; loudness core-MAME dB: mean {d.mean():+.2f}, range {d.min():+.2f} to {d.max():+.2f}, within 0.5 dB {int((abs(d)<=.5).sum())}, within 1 dB {int((abs(d)<=1).sum())} of {len(d)}; spectrum match per second: mean {c.mean():.4f}, lowest {c.min():.4f}")
    print("  worst seconds",sorted(((round(float(v),2),k) for k,v in enumerate(db) if v is not None),key=lambda t:-abs(t[0]))[:5])
    print("  bands dB:",", ".join(f"{lo}-{hi} Hz {10*np.log10(p[(f>=lo)&(f<hi)].sum()/q[(f>=lo)&(f<hi)].sum()):+.2f}" for lo,hi in ((30,125),(125,250),(250,500),(500,1000),(1000,2000),(2000,4000),(4000,8000),(8000,16000),(16000,24000))), "| clipped samples core/MAME",int((abs(x)>=32767).sum()),int((abs(y)>=32767).sum()))
