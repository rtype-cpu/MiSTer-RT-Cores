"""Scripts for all switches and coin lengths of all sets: scripts/d_<set>_<n>.txt, and tests.txt with the list"""
import random
def mk(name,seed,dsw,four,two,last=1000):
    r=random.Random(seed); L=[(0,'dsw',dsw),(300,'p1',0x80),(306,'p1',0),(340,'p1',0x80),(370,'p1',0),(400,'p1',0x80),(520,'p1',0),(540,'p1',0x40),(546,'p1',0),(570,'p2',0x40 if two else 0x80),(578,'p2',0)]
    f=620
    while f<last:
        for p in ('p1','p2'):
            v=r.choice((1,2,4,8) if four else (1,2)); L.append((f,p,v|0x10)); L.append((f+7,p,v))
        f+=r.choice((12,20,35))
    L.sort(key=lambda x:x[0]); open(f'../scripts/{name}.txt','w').write(''.join(f'{a} {b} 0x{c:02X}\n' for a,b,c in L))
D={'route16':(0xA0,0x09,0xD2,0x7C),'route16a':(0xA8,0x11,0xD8),'speakres':(0x20,0x95,0x4A,0xFF),'stratvox':(0x20,0x97,0x48,0xFD),'spacecho':(0x20,0x97,0x48,0xFD)}
for s in 'route16b route16c route16d route16bl routex routexa'.split(): D[s]=(0xA0,)
for s in 'speakresb stratvoxa stratvoxb spacecho2 speakhlp'.split(): D[s]=(0xB0,)
# one switch at a time
X={'speakres':(0x20,0x21,0x22,0x23,0x24,0x28,0x2C,0x30),'stratvox':(0x20,0x21,0x22,0x24,0x28,0x2C,0x30),'spacecho':(0x20,0x21,0x22,0x24,0x28,0x2C,0x30)}
x=open('../xtests.txt','w')
for s,v in X.items():
    for d in v: mk(f'x_{s}_{d:02X}',77,d,False,False); x.write(f'{s} x_{s}_{d:02X}\n')
o=open('../tests.txt','w')
for s,v in D.items():
    for i,d in enumerate(v): n=f'd_{s}_{i}'; mk(n,hash((i,d))%9999,d,'rout' in s,i%2==1); o.write(f'{s} {n}\n')

# attackers: wave number 2, 3, 4 written to RAM; bonus life: score 6000, 9000. Byte 4124 counts attacks by two, 4029 lives, 4028 bonus given
y=open('../ytests.txt','w')
def add(n,L):
    p=f'../scripts/{n}.txt'; T=[l.split() for l in open(p)]+L; T.sort(key=lambda x:int(x[0])); open(p,'w').write(''.join(f'{a} {b} {c}\n' for a,b,c in T))
for s in ('speakres','stratvox','spacecho'):
    for d in (0x20,0x24,0x28,0x2C):
        n=f'y_{s}_{d:02X}'; mk(n,78,d,False,False,1500); add(n,[(f,m,v) for i,f in enumerate((640,920,1200)) for m,v in (('m4023',f'0x{i+2:02X}'),('m4124','0x00'))]); y.write(f'{s} {n}\n')
for d in (0x20,0x30): n=f'b_speakres_{d:02X}'; mk(n,78,d,False,False,1500); add(n,[(640,'m4021','0x60'),(1080,'m4021','0x90')]); y.write(f'speakres {n}\n')
