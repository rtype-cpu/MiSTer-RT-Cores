# flip.py <a.pic> <a.log> <b.pic> <b.log> <first picture>: is b the exact half turn of a? What does not fit must be explained by
#   writes made while the beam was in the picture, in either run
import sys
P=49152;A=open(sys.argv[1],'rb').read();B=open(sys.argv[3],'rb').read();N=min(len(A),len(B))//P;first=int(sys.argv[5])
def log(f):
    w={};st={}
    for l in open(f):
        n,y,a,d=l.split();w.setdefault(int(n),[]).append((int(y),int(a,16),int(d,16)))
    return w
WA,WB=log(sys.argv[2]),log(sys.argv[4])
seqA=[(n,a,d) for n in sorted(WA) for y,a,d in WA[n]];seqB=[(n,a,d) for n in sorted(WB) for y,a,d in WB[n]]
print('writes in both runs equal, picture by picture:',seqA==seqB,len(seqA))
eq=0;ex=0;un=[];tot=0;detail=[];p1=0;bx=by=255
for n in range(N):
    w=sorted(set(WA.get(n,[]))|set(WB.get(n,[]))) ; start=(p1,bx,by); balls={(p1,bx,by)}
    for y,a,d in WA.get(n,[]):
        if a==0x80:p1=d>>3&1
        elif a==0x8002:bx=d
        elif a==0x8003:by=d
        balls.add((p1,bx,by))
    if n<first: continue
    a=A[n*P:n*P+P];b=B[n*P:n*P+P][::-1];tot+=1
    if a==b: eq+=1;continue
    ok=set()
    vis=[q for W in(WA,WB) for q in W.get(n,[]) if q[0]<192]
    for y,ad,d in vis:
        if ad>=0x8002 or ad==0x80:
            for f,x,yy in balls:
                if x==255: continue
                yy=(yy>>4)*12+(yy&15)
                if f: x,yy=255-x,191-yy
                ok|={(yy+j)*256+x+i for i in range(4) for j in range(4) if yy+j<192 and x+i<256}
        if 0x3000<=ad<0x3200:
            for f in {q[0] for q in balls}:
                k=ad-0x3000;c,rw=k&31,k>>5
                if f: c,rw=31-c,15-rw
                ok|={(rw*12+j)*256+c*8+i for i in range(8) for j in range(12)}
        if ad==0x80: ok|=set(range(P))
    df=[i for i in range(P) if a[i]!=b[i]]
    bad=[i for i in df if i not in ok]
    if bad: un.append((n,len(df),len(bad)))
    else: ex+=1
    detail.append((n,len(df),min(q[0] for q in vis) if vis else -1,max(q[0] for q in vis) if vis else -1))
print('pictures',tot,'exact half turns',eq,'explained by writes during the picture',ex,'not explained',un)
print('picture:dots(lines of the writes)',' '.join('%d:%d(%d-%d)'%d for d in detail[:40]))
