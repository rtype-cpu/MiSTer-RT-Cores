# cmp_pause.py a b : two runs of the core, every 1/50 s of game time. Pauses must not change the game.
import sys
a,b=sys.argv[1:3]
def rd(n,z):
    f=open(n,'rb');o=[]
    while True:
        x=f.read(z)
        if len(x)<z:return o
        o.append(x)
for k,z in(('.vram',24576),('.ram',1024)):
    x,y=rd(a+k,z),rd(b+k,z);n=min(len(x),len(y));print(k,'%d/%d equal'%(sum(p==q for p,q in zip(x,y)),n),[i for i in range(n) if x[i]!=y[i]][:5])
g=lambda n:[l.split()[:3] for l in open(n+'.ay')]
x,y=g(a),g(b);print('ay %d/%d equal with their 1/50 s'%(sum(p==q for p,q in zip(x,y)),max(len(x),len(y))))
