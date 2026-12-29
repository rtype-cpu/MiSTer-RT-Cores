"""attackers (Y_) and bonus life (B_) for all 8 Speak & Rescue sets, wave number and score written to RAM"""
import random
S='speakres speakresb stratvox stratvoxa stratvoxb spacecho spacecho2 speakhlp'.split(); o=open('all_Y.txt','w')
def mk(n,s,d,X):
    r=random.Random(78); L=[(0,'dsw',d),(300,'p1',0x80),(306,'p1',0),(340,'p1',0x80),(370,'p1',0),(400,'p1',0x80),(520,'p1',0),(570,'p2',0x80),(578,'p2',0)]+X; f=620
    while f<1500:
        v=r.choice((1,2)); L+=[(f,'p1',v|0x10),(f+7,'p1',v)]; f+=r.choice((12,20,35))
    L.sort(key=lambda x:x[0]); open(f'scripts/{n}.txt','w').write(''.join(f'{a} {b} 0x{c:02X}\n' for a,b,c in L)); o.write(f'{s} {n} 1500 20 0\n')
for s in S:
    for d in (0x20,0x24,0x28,0x2C): mk(f'Y_{s}_{d:02X}',s,d,[(f,m,v) for i,f in enumerate((640,920,1200)) for m,v in (('m4023',i+2),('m4124',0))])
for s in S[:2]:
    for d in (0x20,0x30): mk(f'B_{s}_{d:02X}',s,d,[(640,'m4021',0x60),(1080,'m4021',0x90)])
