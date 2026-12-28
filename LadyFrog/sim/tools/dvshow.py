"""dvshow.py : what every switch value changes: program variables at picture 250 against the default, and digits on the screen at 405"""
import glob,sys,numpy as np
N=0x880+0x100+0x2000
def ram(s,a,b): return np.fromfile(f'out/dv/dv_{s}_{a}_{b}.ram',np.uint8).reshape(-1,N)
def text(m,f):
    v=m[f,0x80:0x880].reshape(32,32,2)[:,:,0]; return [''.join(chr(c) if 48<=c<=57 or 65<=c<=90 else ' ' for c in v[::-1,k]).strip() for k in range(32)]
for s,d in (('ladyfrog',('0xDA','0xF5')),('toucheme',('0xFA','0xFF'))):
    R=ram(s,*d); print(s,'default',d); print('   ',[t for t in text(R,410) if t][:6],[t for t in text(R,470) if t][:9])
    for p in sorted(glob.glob(f'out/dv/dv_{s}_*.ram')):
        a,b=p[:-4].split('_')[-2:]; 
        if (a,b)==d: continue
        m=ram(s,a,b); w=0x980
        q=[x for x in np.nonzero(m[250,w+0xD00:w+0x1000]!=R[250,w+0xD00:w+0x1000])[0]]
        print(a,b,{hex(0xED00+int(x)):f'{int(R[250,w+0xD00+x])}->{int(m[250,w+0xD00+x])}' for x in q[:8]},[t for t in text(m,410) if t][2:5],[t for t in text(m,470) if t][2:9])
