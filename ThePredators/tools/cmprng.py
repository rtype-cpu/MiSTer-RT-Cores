import sys
def rd(f):
    d={}
    for l in open(f'work/rng/{f}.txt'):
        t,k,a,v=l.split()
        if k=='R': d.setdefault(a,[]).append((float(t),v))
    return d
c,m=rd('c'),rd('m')
for a in c:
    C=[x for x in c[a] if x[0]>=2.9]; M=m.get(a,[])
    k=next((i for i in range(len(M)) if [x[1] for x in M[i:i+6]]==[x[1] for x in C[:6]] and abs(M[i][0]-C[0][0])<.3),None)
    print(a,len(C),len(M),'align',k,'last',C[-1],M[-1])
    if k is None: continue
    n=next((i for i in range(min(len(C),len(M)-k)) if C[i][1]!=M[k+i][1]),None); print(' first differing value',n, C[max(0,n-2):n+3] if n is not None else '', M[k+max(0,n-2):k+n+3] if n is not None else '')
    j=next((i for i in range(min(len(C),len(M)-k)) if abs(C[i][0]-M[k+i][0])>.03),None); print(' first differing time',j, C[max(0,j-2):j+3] if j is not None else '', M[k+max(0,j-2):k+j+3] if j is not None else '')
