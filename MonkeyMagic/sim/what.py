# what happened in each capture: score, lives, round, turns, sounds started, flips
import sys
R=1040
for f in sys.argv[1:]:
    d=open(f,'rb').read();N=len(d)//R;g=lambda n,a:d[n*R+16+a-0x2000]
    sc=lambda a:max(g(n,a+2)*65536+g(n,a+1)*256+g(n,a) for n in range(5,N))
    snd=[0]*8
    for n in range(1,N):
        p=d[(n-1)*R+9];q=d[n*R+9]
        if p!=q and q>>7 and not p>>7 or (p>>7==0 and n==1): snd[~q&7]+=1
        elif p!=q and q>>7: snd[~q&7]+=0
    # a sound is chosen with bit 7 low in RAM copy 216A for one picture
    for n in range(1,N):
        if g(n,0x216a)<8 and g(n-1,0x216a)!=g(n,0x216a): snd[~g(n,0x216a)&7]+=1
    print(f.split('/')[-1],N,'score %x %x'%(sc(0x2003),sc(0x2006)),'lives',sorted({g(n,0x2159) for n in range(5,N)}),'round max',max(g(n,0x215a) for n in range(5,N)),'player changes',sum((d[n*R+8]^d[n*R-R+8])>>3&1 for n in range(5,N)),'credits',max(g(n,0x200a) for n in range(5,N)),'ball y nibble>11',sum((d[n*R+11]&15)>11 and d[n*R+11]!=255 for n in range(N)),'colour',{hex(d[n*R+8]) for n in range(N)},'snd',snd)
