import gzip,glob
C=14318181.8
def rd(p):
    d={i:[] for i in range(8)}
    for l in gzip.open(p,'rt'):
        t=l.split()
        if t[0]=='d': d[int(t[2])].append((int(t[1])/C,int(t[3],16),int(t[4],16)))
    return d
for nm,p in(('MAME','m/log.txt.gz'),('own','t0/snd.txt.gz')):
    d=rd(glob.glob('s345/**/'+p,recursive=True)[0])
    for k in range(8):
        x=[a for a in d[k] if 29<a[0]<84]; seg=[];s=0
        for i in range(1,len(x)+1):
            if i==len(x) or x[i][0]-x[i-1][0]>0.02: seg.append(x[s:i]); s=i
        import collections
        v=collections.Counter(a[1] for a in x)
        play=sum(g[-1][0]-g[0][0] for g in seg); loud=sum(g[-1][0]-g[0][0] for g in seg)
        ends=collections.Counter(g[-1][1] for g in seg)
        aud=sum(n for vv,n in v.items() if vv>0)
        print(nm,'conv',k,'pieces',len(seg),'plays %.1f s of 55'%play,'loudness share',[(hex(a),round(n/len(x),2)) for a,n in v.most_common(6)],'loudness at end of piece',[(hex(a),n) for a,n in ends.most_common(5)])
