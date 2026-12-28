import sys
def L(p):
    q=[];ct=0
    for l in open(p):
        w=l.split()
        if w[1]=='out' and w[2] not in('00','40'): q.append((float(w[0])/16683,w[2],w[3]))
    return q
def coins(q):
    n=0;o=0
    for f,p,v in q:
        if p=='b0':
            c=int(v,16)>>1&1; n+=c&~o; o=c
    return n
for g,b in (('m','5'),('t','2')):
    r=L(f'out/r{g}9f/m.log')
    for d in ('9e','9d','9c','9b','9a','99','98','97','bf','df'):
        q=L(f'out/r{g}{d}/m.log'); k=next((i for i,(x,y) in enumerate(zip(r,q)) if x[1:]!=y[1:]),None)
        k2=[x for x in r if x[1][0]==b]; q2=[x for x in q if x[1][0]==b]; m=next((y[0] for x,y in zip(k2,q2) if x[1:]!=y[1:]),None)
        n=lambda z,p:sum(1 for x in z if x[1]==p)
        print(g,d,'first other write at frame',None if k is None else round(r[k][0]),'first other picture copy at frame',None if m is None else round(m),'music',n(r,'81'),n(q,'81'),'samples',n(r,'d0'),n(q,'d0'),'copies',len(k2)//6,len(q2)//6,'coins',coins(r),coins(q))
    a,c=(L(f'out/a{g}{d}/m.log') for d in ('9f','bf')); print(g,'demo 6000 frames 9f/bf: music',n(a,'81'),n(c,'81'),'samples',n(a,'d0'),n(c,'d0'))
