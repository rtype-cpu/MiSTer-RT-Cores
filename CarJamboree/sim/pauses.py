"""pauses.py <wav or s16> ...: every pause of the sound of 0.25 s or more, from 28 s on"""
import sys,wave,numpy as np
def env(f):
    if f.endswith('.wav'):
        w=wave.open(f);x=np.frombuffer(w.readframes(w.getnframes()),np.int16).reshape(-1,w.getnchannels())[:,0]
    else: x=np.fromfile(f,np.int16)
    x=x[:len(x)//480*480].reshape(-1,480).astype(np.float32);return np.ptp(x,axis=1)
def pauses(f,least=25,quiet=40):
    q=np.concatenate([[0],(env(f)<quiet).astype(int),[0]]);d=np.diff(q);a=np.where(d==1)[0];b=np.where(d==-1)[0]
    return [(x/100,(y-x)/100) for x,y in zip(a,b) if y-x>=least and y>2900]
if __name__=='__main__':
    for f in sys.argv[1:]:
        p=pauses(f);l=sorted((d for _,d in p),reverse=True);print(f,len(p),'pauses, longest',l[:12],'sum %.1f s'%sum(l))
