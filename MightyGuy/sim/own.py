# own.py dir part parts step flip : draws every step-th picture from the core's own memory and compares
import sys,numpy as np
d,part,parts,step,flip=sys.argv[1],*map(int,sys.argv[2:6]); W,H=256,224
R=np.fromfile('roms/rom.bin',np.uint8)
nib=lambda a,n:np.stack([R[a:a+n]&15,R[a:a+n]>>4],-1).reshape(-1)
tiles=nib(0x28000,0x8000).reshape(-1,8,8); chars=nib(0x30000,0x2000).reshape(-1,8,8)
o0a,o0b,o1a,o1b=(R[a:a+n] for a,n in((0x32000,0x2000),(0x34000,0x2000),(0x18000,0x8000),(0x20000,0x8000)))
P=[R[0x36000+k*256:0x36100+k*256].astype(int)&15 for k in range(5)]
rgb=(P[0]*17<<16)|(P[1]*17<<8)|P[2]*17
def sprite(c,bank):                        # 16 x 16 pens
    A,B=(o1a,o1b) if c&128 else (o0a,o0b); base=((bank<<13) if c&128 else 0)|(c&127)<<6
    gy,gx=np.mgrid[0:16,0:16]; ad=base|gy<<2|gx>>2; s=np.where(gx&2,A[ad],B[ad]); return np.where(gx&1,s>>4,s&15)
def draw(m,r,fl):
    tm,at=m[4096:6144].astype(int),m[6144:8192].astype(int); fg=m[8192:9216].astype(int); ob=m[9216:9472].astype(int)
    v,h=np.mgrid[16:240,0:256]; hf=h^(255 if fl else 0); vf=v^(255 if fl else 0)
    bx=(hf+(r[1]|(r[2]&1)<<8))&511; by=(vf+r[3])&255; k=(by>>3)*64+(bx>>3); a=at[k]
    c=P[3][((a>>4&1)<<4)|tiles[tm[k]|(a&3)<<8,by&7,bx&7]]; pen=192|(a>>2&3)<<4|c
    full=np.full((256,256),15); bank=r[0]>>4&3
    for n in range(64):
        y,cd,s,x=ob[n*4:n*4+4]; px=sprite(cd,bank); 
        if s&4: px=px[:,::-1]
        if s&8: px=px[::-1]
        col=P[4][(s>>4)<<4|px]; X=(x|(s&1)<<8)-128; Y=(240-y)&511
        for j in range(16):
            yy=(Y+j)&511
            if yy>255: continue
            for i in range(16):
                if col[j,i]!=15 and 0<=X+i<256: full[yy,X+i]=col[j,i]
    if fl: full=full[::-1,::-1]
    q=full[16:240]; front=((a&128)!=0)&(c>=12); pen=np.where((q!=15)&~front,128|q,pen)
    t=chars[fg[(vf>>3)*32+(hf>>3)],vf&7,hf&7]; return rgb[np.where(t!=15,t,pen)]
ia=np.array(open(d+'/t.idx').read().split(),int); ra=np.memmap(d+'/t.raw','<u4','r'); ra=ra[:len(ra)//(W*H)*(W*H)].reshape(-1,H,W)
ram=np.memmap(d+'/t.ram',np.uint8,'r'); ram=ram[:len(ram)//9472*9472].reshape(-1,9472)
regs=[]; cur=[0]*4
for l in open(d+'/t.log'):
    t=l.split()
    if len(t)<4: break
    if t[1]=='frame': regs.append(list(cur))
    elif t[1]=='main' and t[2] in('40','41','42','43'): cur[int(t[2])-40]=int(t[3],16)
N=min(len(ia)-3,len(ram)-3,len(regs)-3); S=range(300+part*step,N,step*parts); eq=mid=0; bad=[]
for i in S:
    if ia[i]>=len(ra): break
    p=ra[ia[i]]&0xffffff; D=[]
    for k in (0,-1):
        e=draw(ram[i+k],regs[i+k],flip)!=p; D.append(e)
        if not e.any(): eq+=1; break
    else:
        e=D[0]&D[1]&(draw(ram[i-2],regs[i-2],flip)!=p)&(draw(ram[i+1],regs[i+1],flip)!=p)
        if e.any(): bad.append((i,int(D[0].sum()),int(D[1].sum()),int(e.sum())))
        else: mid+=1
print('part',part,'to frame',N,'equal',eq,'mid-picture',mid,'other',len(bad),bad[:8])
