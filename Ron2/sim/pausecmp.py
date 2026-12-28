"""pausecmp.py base.log paused.log: the same game with and without pauses. Times are clocks of the game (pause taken out)"""
import sys
def rd(p):
    o={'W':[],'I':[],'P':[]}
    for l in open(p): f=l.split(); o[f[0]].append((tuple(f[1:-1]),int(f[-1])))
    return o
a,b=rd(sys.argv[1]),rd(sys.argv[2]); bad=0
for k,n in(('P','pictures (4 KB of memory, sound)'),('I','interrupts'),('W','port writes')):
    x,y=a[k],b[k]; d=sum(p[0]!=q[0] for p,q in zip(x,y)); t=max((abs(p[1]-q[1]) for p,q in zip(x,y)),default=0)
    bad+=d+(len(x)!=len(y)); print(f"{n}: {len(x)} and {len(y)}, {d} different, time at most {t} clocks apart",end='; ')
print('EQUAL' if not bad else 'DIFFERENT')
