# cmplog.py <core log> <mame log>: first difference in what the 68000 writes to the stations and sound boards, and the time offset
import sys
R=lambda f:[l.split() for l in open(f) if len(l.split())>2]
def key(l,m=0): return (l[1],l[2],l[3]) if len(l)>3 else (l[1],l[2])
a,b=R(sys.argv[1]),R(sys.argv[2]); t0=float(a[0][0]); b=[l for l in b if len(l)>2]
# align on the first time in the core log
i0=0
if len(sys.argv)>3: i0=next(i for i,l in enumerate(b) if float(l[0])>=t0-0.002)
for s in '0123':
    A=[l for l in a if l[1]==s]; B=[l for l in b if l[1]==s]
    if i0: B=[l for l in B if float(l[0])>=float(sys.argv[3])]; A=[l for l in A if float(l[0])>=float(sys.argv[3])]
    n=min(len(A),len(B)); d=next((i for i in range(n) if key(A[i])!=key(B[i])),n)
    print('station',s,'writes',len(A),len(B),'equal for',d, 'last equal at',A[d-1][0] if d else None,B[d-1][0] if d else None, 'then',A[d] if d<n else None,B[d] if d<n else None)
A=[l for l in a if l[1][0]=='S']; B=[l for l in b if l[1][0]=='S']; n=min(len(A),len(B))
for x,y in zip(A[:12],B[:12]): print(x,y)
