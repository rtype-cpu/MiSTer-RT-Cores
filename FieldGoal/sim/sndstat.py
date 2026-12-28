# sndstat.py file.pcm : for each 1.5 s part from 1 s on: level and pitch
import sys,struct,array,math
a=array.array('h',open(sys.argv[1],'rb').read())
import numpy as np
x=np.array(a,float)
names=['side 8V','goal 4V','out 128V','paddle 16V','yellow 32V','red 64V','blue 16V','TARGET','DOWN','LAUGH']
for i,n in enumerate(names):
    s=int(48000*(1+1.5*i)); y=x[s:s+48000]
    out=[]
    for k in range(8):
        w=y[k*6000:(k+1)*6000]; w=w-w.mean(); f=np.abs(np.fft.rfft(w*np.hanning(6000),48000)); out.append(f"{np.argmax(f)}/{w.std():.0f}")
    print(n.ljust(11),' '.join(out),'after',f"{x[s+54000:s+66000].std():.0f}", 'peak',int(abs(y).max()))
