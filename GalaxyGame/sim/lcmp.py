import glob,os
T=0;W=0;D=0;P=0
for f in sorted(glob.glob('r/L*_?000')):
    s,a=f[3:].split('_'); a=int(a)
    m=[l.split() for l in open(f'r/m{s}')]; c=[l.split() for l in open(f)]
    n=[k for k in range(len(c)) if c[k][:4]!=m[k][:4]]
    t=sum(int(x[4]) for x in c[a+1:])/39583333; ps=len(c)-a-1
    long=sum(int(x[4])>2*658944*1.02 for x in c[a+1:])
    print(f"seed {s} steps {a}-{len(c)}: {t:.2f} s, {ps/t:.2f} steps/s, display writes {sum(int(x[1]) for x in c[a:])}, different steps {len(n)}, steps over two periods {long}")
    T+=t;D+=len(n);W+=sum(int(x[1]) for x in c[a:]);P+=ps
print(f"total {T:.1f} s, {P} steps, {W} writes, {D} different")
