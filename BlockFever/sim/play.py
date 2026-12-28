# what happened in each capture: highest score of each player, lives lost, turns, lamps, tones
import sys
R=1040
for f in sys.argv[1:]:
    d=open(f,'rb').read();N=len(d)//R;g=lambda n,a:d[n*R+16+a-0x1000]
    s1=max(g(n,0x1145)*256+g(n,0x1146) for n in range(N));s2=max(g(n,0x1147)*256+g(n,0x1148) for n in range(N))
    lamp=[n for n in range(1,N) if d[n*R+9]&1 and not d[n*R-R+9]&1]
    fl=sum((d[n*R+8]^d[n*R-R+8])>>3&1 for n in range(2,N)); t=[sum(d[n*R+8]>>k&1 for n in range(N)) for k in range(3)]
    big=sum(sum(a!=b for a,b in zip(d[n*R+528:n*R+1040],d[n*R-R+528:n*R-R+1040]))>60 for n in range(5,N))
    print(f.split('/')[-1],N,'score %x %x'%(s1,s2),'lives',sorted({g(n,0x1149) for n in range(N)}),'racket',sorted({g(n,0x1141) for n in range(N)}),'turns',fl,'replay lamp at',lamp[:3],'tone pictures',t,'large redraws',big)
