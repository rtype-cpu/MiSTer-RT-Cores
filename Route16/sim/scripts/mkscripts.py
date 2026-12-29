import random
def mk(name,seed,dsw,events,start,last,both=False,four=True):
    r=random.Random(seed); L=[(0,'dsw',dsw)]+events
    f=start
    while f<last:
        for p in (('p1','p2') if both else ('p1',)):
            v=r.choice((1,2,4,8) if four else (1,2))|(0x10 if r.random()<(.4 if four else .7) else 0)
            L.append((f,p,v))
            if not four: L.append((f+7,p,v&0xF))
        f+=r.choice((12,20,35,60))
    L.sort(key=lambda x:x[0])
    open(f'../scripts/{name}.txt','w').write(''.join(f'{a} {b} 0x{c:02X}\n' for a,b,c in L))
coin=lambda f,n=6,b=0x80:[(f,'p1',b),(f+n,'p1',0)]
btn=lambda f,b:[(f,'p2',b),(f+8,'p2',0)]
# Route 16: upright 20, demo sounds 80
mk('r_one',1,0xA0,coin(600)+btn(900,0x80),1000,7000)
mk('r_two',2,0xA0,coin(600)+coin(640)+btn(900,0x40),1000,7000)
mk('r_twoc',3,0x80,coin(600)+coin(640)+btn(900,0x40),1000,7000,True)
mk('s_one',4,0x20,coin(600)+btn(900,0x80),1000,7000,four=False)
mk('s_two',5,0xA0,coin(600)+coin(640)+btn(900,0x40),1000,7000,four=False)
mk('s_twoc',6,0x80,coin(600)+coin(640)+btn(900,0x40),1000,7000,True,False)
# three minutes, cocktail table, two players, new coins and a new start now and then
again=[e for k in range(1,12) for f in (k*900,) for e in coin(f+20)+coin(f+60)+btn(f+100,0x40)]
mk('L_route16',7,0x80,again+btn(1200,0x40),1000,10800,True)
mk('L_speakres',8,0x00,again+btn(1200,0x40),1000,10800,True,False)
mk('L_spacecho',9,0x02,again+btn(1200,0x40),1000,10800,True,False)
mk('L_stratvox',10,0x00,again+btn(1200,0x40),1000,10800,True,False)
