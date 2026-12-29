"""All 16 sets: P_ one player 60 s, T_ two players at a cocktail table 60 s, U_ the same upright, W_ one switch at a time. Lists all_*.txt"""
import random
R='route16 route16a route16b route16c route16d route16bl routex routexa'.split()
S='speakres speakresb stratvox stratvoxa stratvoxb spacecho spacecho2 speakhlp'.split()
def play(L,r,f,last,four,both):
    while f<last:
        for p in (('p1','p2') if both else ('p1',)):
            v=r.choice((1,2,4,8) if four else (1,2)); L+=[(f,p,v|(0x10 if r.random()<.6 else 0)),(f+7,p,v)]
        f+=r.choice((12,20,35,60) if four else (12,20,35))
def out(n,L):
    L.sort(key=lambda x:x[0]); open(f'scripts/{n}.txt','w').write(''.join(f'{a} {b} 0x{c:02X}\n' for a,b,c in L))
tap=lambda f,p,b,n=6:[(f,p,b),(f+n,p,0)]
lists={k:open(f'all_{k}.txt','w') for k in 'PTUW'}
for i,s in enumerate(R+S):
    four=s in R
    # new coins and a new start every 15 seconds: nothing happens while a game runs
    again=lambda b:[e for k in range(1,4) for f in (k*900,) for e in tap(f+20,'p1',0x80)+tap(f+60,'p1',0x80)+tap(f+100,'p2',b,8)]
    for k,dsw,both,b in(('P',0xA0 if four else 0x20,False,0x80),('T',0x80 if four else 0x00,True,0x40),('U',0xA0 if four else 0x20,True,0x40)):
        r=random.Random(100*i+(7 if k=='P' else 9)); L=[(0,'dsw',dsw)]+tap(300,'p1',0x80)+tap(340,'p1',0x80)+tap(420,'p2',b,8)+again(b)
        play(L,r,520,3600,four,both); out(f'{k}_{s}',L); lists[k].write(f'{s} {k}_{s}\n')
    if four: V=[0xA0,0xA1,0xA2,0xA4,0xA8,0xB0,0xB8,0x80,0xE0,0x20]
    elif s.startswith('speakres'): V=[0x20,0x21,0x22,0x23,0x24,0x28,0x2C,0x30,0x00,0x60,0xA0]
    else: V=[0x20,0x21,0x22,0x24,0x28,0x2C,0x30,0x00,0x60,0xA0]
    for d in V:
        r=random.Random(55); L=[(0,'dsw',d)]+tap(700,'p1',0x80)+tap(740,'p1',0x80)+tap(800,'p2',0x80,8); play(L,r,900,1500,four,False)
        out(f'W_{s}_{d:02X}',L); lists['W'].write(f'{s} W_{s}_{d:02X}\n')
