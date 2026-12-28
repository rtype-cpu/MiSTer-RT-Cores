import numpy as np,sys
P=131071; sr=0; st=np.zeros(P,int)
for i in range(P):
    if (sr&0x1fe01)==0x1fe00: st[i]=(~sr&0x1f8)>>3|64
    sr=(sr>>1)|(((sr>>12&1)^(~sr&1))<<16)
M=[0,194,214,255]; col=lambda i:(M[(i>>4&1)<<1|i>>5&1],M[(i>>2&1)<<1|i>>3&1],M[(i&1)<<1|i>>1&1])
lut={col(i):i for i in range(64)}
Q=768*224*4; d=np.fromfile(sys.argv[1],np.uint8).reshape(-1,224,768,4)
pos={}
for i in range(P):
    if st[i]: pos.setdefault(st[i]&63,[]).append(i)
pos={k:np.array(v) for k,v in pos.items()}
for k,a in enumerate(d):
    h=np.zeros(P,int); n=0
    for y,x in zip(*np.nonzero(a[:,:,:3].any(2))):
        c=tuple(int(v) for v in a[y,x,2::-1])
        if x%3==0 or x%3==1:
            if c in lut and lut[c]&63 in pos and c!=(0,0,0): h[(pos[lut[c]]-((y+16)*512+x//3*2+(x%3>0)))%P]+=1; n+=1
    o=int(h.argmax()); print(k,'points',n,'origin',o,o-P,'hits',h[o])
