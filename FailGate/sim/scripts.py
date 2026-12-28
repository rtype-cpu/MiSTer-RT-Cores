"""Makes the input scripts in play/: repeatable random play"""
import random
def moves(seed,ports,a,b):      # bits: 1 up, 2 down, 4 left, 8 right, 10 button 1 (wave), 20 button 2 (thrust)
    r=random.Random(seed); o=[]
    for p in ports:
        t=a
        while t<b:
            d=r.choice([1,2,4,8,9,10,5,6]); end=t+r.randint(15,60); m=d|(0x20 if r.random()<.7 else 0)
            if r.random()<.6: o.append((t,p,0xff&~m&~0x10)); t+=5
            o.append((t,p,0xff&~m)); t=max(t+5,end)
    return o
def w(n,l): open(f'play/{n}.txt','w').write(''.join(f'{t} {p} {v:#04x}\n' for t,p,v in sorted(l,key=lambda q:q[0])))
def press(t,p,m,idle=0xff,n=8): return [(t,p,idle&~m if idle==0xff else idle|m),(t+n,p,idle)]
coin=lambda t,m:press(t,'coin',m,0xfc,6)
start=coin(200,1)+coin(230,1)+press(300,'sys',0x10)
up=lambda n:sum((press(330+k*16,'p1',1,n=8) for k in range(n)),[])
for k in range(6): w(f'play{k+1}',start+up(k)+press(430,'p1',0x10)+moves(k+1,['p1'],600,4000))
w('two',start+coin(250,2)+coin(270,2)+press(400,'p1',0x10)+press(600,'sys',0x20)+moves(12,['p1','p2'],640,4000))
w('dip',sum((coin(200+15*k,1 if k<5 else 2) for k in range(10)),[])+press(350,'sys',0x10)+press(430,'p1',0x10)+moves(3,['p1'],560,900))
# long two player games, one for each world, with more coins and starts so that play goes on
for k in range(6):
    more=sum((coin(t,1)+coin(t+20,2)+press(t+50,'sys',0x30) for t in range(1500,4000,400)),[])
    w(f'long{k+1}',start+coin(250,2)+coin(270,2)+up(k)+press(430,'p1',0x10)+press(600,'sys',0x20)+more+moves(20+k,['p1','p2'],640,4000))
