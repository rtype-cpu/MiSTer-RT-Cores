"""dotcmp.py rom.bin run.dump : draws each picture anew out of the two maps, the ROMs and the colour PROMs, and compares all 256 x 224 dots
   dotcmp.py rom.bin mame <folder> [every]: the same drawing, shapes only, against MAME's own pictures"""
import sys,gzip,numpy as np
rom=np.frombuffer(open(sys.argv[1],'rb').read(),np.uint8)
B,N4,L4=rom[0x6800:0x7000],rom[0x7000:0x7800],rom[0x7800:0x8000]; C1=rom[0x8000:0x8020]; N2=rom[0x8020:0x8120]&15; M2=rom[0x8120:0x8220]&15
y,x=np.mgrid[0:224,0:256]; cell=(y>>3)*32+(x>>3)
def dots(maps):
    u=maps[:1024][cell].astype(int); l=maps[1024:2048][cell].astype(int); s=7-(x&7)
    return u,l,N4[u*8+(y&7)]>>s&1,L4[u*8+(y&7)]>>s&1,B[l*8+(y&7)]>>s&1
def draw(maps,m1,m2):
    u,l,a,b,c=dots(maps); pen=np.where((a==1)&(b==0),N2[u>>3],np.where(b==1,M2[u>>3],np.where(c==1,M2[128+(l>>3)],0)))
    col=C1[pen]; g=(~col>>2)&1
    red=(pen==13)&(((x>>3==1)&(y>>4==m1)&(m1!=15))|((255-x>>3==1)&(223-y>>4==m2)&(m2!=15)))
    return ((~col>>1)&1)<<2|(g&~red)<<1|((~col>>3)&1)
if sys.argv[2]=='mame':
    d=sys.argv[3]; ev=int(sys.argv[4]) if len(sys.argv)>4 else 1; P=gzip.open(d+'/pix.gz'); R=gzip.open(d+'/ram.gz'); H=[]; k=ok=skip=0; bad=[]
    while True:
        q=R.read(4096); p=P.read(256*240*4)
        if len(q)<4096 or len(p)<256*240*4: break
        q=np.frombuffer(q,np.uint8); H=(H+[np.concatenate([q[:1024],q[2048:3072]])])[-4:]
        if k%ev==0 and len(H)==4:
            if all((h==H[0]).all() for h in H):
                p=np.frombuffer(p,np.uint8).reshape(240,256,4)[:224]; _,_,a,b,c=dots(H[0]); v=a*4+b*2+c
                rgb=np.array([[0,0,0],[255,255,255],[255,255,0],[255,255,0],[0,0,255],[0,0,255],[255,255,255],[255,255,255]])[v]; n=int((p[:,:,2::-1]!=rgb).any(2).sum()); ok+=n==0; bad+=[(k,n)] if n else []
            else: skip+=1
        k+=1
    print('MAME: %d still pictures the same as drawn, %d not %s, %d not still'%(ok,len(bad),bad[:5],skip))
else:
    f=open(sys.argv[2],'rb'); S=4+2052+57344; ok=skip=lit=0; bad=[]; first=last=0
    while len(q:=f.read(S))==S:
        n=int.from_bytes(q[:4],'little'); b=np.frombuffer(q,np.uint8); mp=b[4:2052]; m1,m2,turn,still=(int(v) for v in b[2052:2056]); im=b[2056:].reshape(224,256)
        if turn: im=im[::-1,::-1]
        if not still: skip+=1; continue
        w=draw(mp,m1,m2); d=im!=w; first+=int((w[:,0]>0).sum()); last+=int((w[:,255]>0).sum()); lit+=int((w>0).sum())
        if d.any(): bad.append((n,int(d.sum()),'columns',int(np.where(d.any(0))[0].min()),int(np.where(d.any(0))[0].max())))
        else: ok+=1
    print('core: %d still pictures the same as drawn, every one of 256 x 224 dots, %d not %s, %d not still; dots alight in them: %d, in column 0: %d, in column 255: %d'%(ok,len(bad),bad[:5],skip,lit,first,last))
