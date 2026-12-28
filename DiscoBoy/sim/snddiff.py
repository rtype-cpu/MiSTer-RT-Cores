import sys,difflib,collections
K=('ym','bank','adp')
def f(p,k): return [(int(l.split()[0]),l.split()[2]+l.split()[3]) for l in open(p) if f' {k} ' in l]
for n in sys.argv[1:]:
    for k in K:
        x,y=f(f'out/{n}/t.log',k),f(f'out/{n}/m.log',k); a=collections.Counter(v for t,v in x); b=collections.Counter(v for t,v in y)
        # walk along: at a difference find the shortest shift after which 40 writes are the same again
        i=j=0; ep=[]
        while i<len(x) and j<len(y):
            if x[i][1]==y[j][1]: i+=1; j+=1; continue
            best=None
            for s in range(1,1500):
                for u in range(0,s+1):
                    v=s-u
                    if [q[1] for q in x[i+u:i+u+40]]==[q[1] for q in y[j+v:j+v+40]]: best=(u,v); break
                if best: break
            if not best: ep.append(('lost',x[i][0]//800000)); break
            ep.append((x[i][0]//800000,best,sorted(q[1] for q in x[i:i+best[0]])==sorted(q[1] for q in y[j:j+best[1]]), round((x[i][0]-y[j][0])/48e3,2))); i+=best[0]; j+=best[1]
        print(n,k,len(x),len(y),'only core',sum((a-b).values()),'only mame',sum((b-a).values()),'episodes (frame, core/mame writes, same set, ms)',len(ep),ep[:14])
