import gzip,sys,collections
for n in sys.argv[1:]:
    m={};L=[];r=None;w=[]
    for l in gzip.open(n+'.gz','rt'):
        p=l.split();t=int(p[0])
        if p[1]=='shm':
            m[p[2]]=p[3]
            if p[2]=='d242': k=int(p[3],16); L.append((t,' '.join(m.get('%04x'%(0xd244+2*i),'?') for i in range(2*k))))
        if p[1]=='ym':
            if p[2]=='0000': r=p[3]
            elif r=='08' and int(p[3],16)&0x78: w.append(t)
    import bisect
    o=collections.OrderedDict()
    for i,(t,c) in enumerate(L):
        if '80 ' not in c+' ' or c[:2] not in('12','13','11','10'): continue
        nx=next((u for u,d in L[i+1:] if d[:1]=='1'),1e12)
        a=bisect.bisect(w,t); z=bisect.bisect(w,min(nx,t+4*8e6)); nt=(w[a]-t)/8e6 if a<len(w) else -1
        o.setdefault(c,[]).append('%.1f(+%.2f,%d notes 4s)'%(t/8e6,nt,z-a))
    print(n); [print('   ',k,v[:5]) for k,v in o.items()]
