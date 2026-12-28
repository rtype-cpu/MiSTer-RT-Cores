import gzip,sys
import numpy as np
S=280*216*4
a=gzip.open(sys.argv[1]);b=gzip.open(sys.argv[2]);R=[];n=e=l=0;bad=[]
def rd(f):
    try:x=f.read(S)
    except EOFError:return None
    return np.frombuffer(x,np.uint8).reshape(216,280,4)[...,:3] if len(x)==S else None
prev=None;cur=rd(a)
while cur is not None:
    nxt=rd(a);y=rd(b)
    if y is None:break
    y=y[::-1,::-1];n+=1
    d=(y!=cur).any((1,2))
    if not d.any(): e+=1
    else:
        m=(y!=cur).any(2)
        for o in(prev,nxt):
            if o is not None: m&=(y!=o).any(2)
        if m.any(): bad.append((n,int(m.sum())))
        else: l+=1
    prev,cur=cur,nxt
print(n,'pictures',e,'equal',l,'every dot from the neighbour picture, other:',len(bad),bad[:15])
