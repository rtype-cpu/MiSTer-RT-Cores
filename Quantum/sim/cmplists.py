# cmplists.py <mvec.txt of MAME> <vec.txt of vecs>: every end point of every list
import sys
def rd(f,s):
    L=[]
    for l in open(f):
        p=l.split()
        if s: p=p[1:]
        if p[0]=='L': L.append([])
        elif L:
            if int(p[3])&4: L[-1].append((0,0,0,0,1))
            else:
                x,y=int(p[1]),int(p[2])
                if not s: x,y=(x-450*65536)*16,(300*65536-y)*16
                L[-1].append((x,y,int(p[4],16),int(p[5]),0))
    return L
A=rd(sys.argv[1],0); B=rd(sys.argv[2],1)[1:]; n=min(len(A),len(B)); eq=cut=bad=pts=lines=0; shown=0; far=0
for i in range(n):
    a,b=A[i],B[i]; k=min(len(a),len(b)); pts+=len(a); lines+=sum(1 for q in a if q[3])
    for p,q in zip(a,b): far=max(far,abs(p[0]-q[0]),abs(p[1]-q[1]))
    if a==b: eq+=1
    elif a==b[:k] and len(b)-len(a) in (0,1,2): cut+=1
    else:
        bad+=1
        if shown<8: shown+=1; d=[j for j in range(k) if a[j]!=b[j]]; print('list',i,'lengths',len(a),len(b),'first difference',d[:1],[(a[j],b[j]) for j in d[:1]])
print('%d/%d lists: %d equal, %d equal up to a new start in MAME, %d different; %d end points, %d of lit lines; largest distance %.5f of a MAME unit'%(len(A),len(B),eq,cut,bad,pts,lines,far/2**20))
