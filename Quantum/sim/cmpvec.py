# cmpvec.py <mvec.txt of MAME> <vec.txt>: end points of all lines
import sys
def rd(f,s):
    L=[]
    for l in open(f):
        p=l.split()
        if s: p=p[1:]
        if p[0]=='L': L.append([[],True,p[1] if len(p)>1 else ''])
        elif p[0]=='DIRTY': L[-1][1]=False  # the processor changed the list: compare up to here
        elif L and L[-1][1]: L[-1][0].append((int(p[1]),int(p[2]),bool(int(p[3])&4),int(p[4],16),int(p[5])))
    return L
A=rd(sys.argv[1],0); B=rd(sys.argv[2],1)[1:]; n=min(len(A),len(B)); ok=dirty=pts=far=0; worst=0; shown=0
C=(450*65536,300*65536)
for i in range(n):
    a=[((x-C[0])*16,(C[1]-y)*16,c,z) if not o else (0,0,0,0) for x,y,o,c,z in A[i][0]]
    b=[(x,y,c,z) if not o else (0,0,0,0) for x,y,o,c,z in B[i][0]]
    if not A[i][1]: dirty+=1; a=a[:-1]; b=b[:len(a)]
    good=len(a)==len(b)
    for k,(p,q) in enumerate(zip(a,b)):
        d=max(abs(p[0]-q[0]),abs(p[1]-q[1]))/2**20; vis=p[3]>0 or q[3]>0
        if d>worst: worst=d
        if d>0.05 or p[2:]!=q[2:]:
            good=False
            if shown<8: shown+=1; print('list',i,A[i][2],'line',k,p,q)
    if len(a)!=len(b) and shown<8: shown+=1; print('list',i,A[i][2],'length',len(a),len(b))
    ok+=good; pts+=len(a)
print('%d lists (%d/%d), %d changed while drawn (compared up to the change), %d equal, %d end points, largest distance %.4f of a MAME unit'%(n,len(A),len(B),dirty,ok,pts,worst))
