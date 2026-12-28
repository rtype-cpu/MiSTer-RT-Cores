import sys,os,glob
H=sys.argv[1]
for d in sorted(glob.glob(H+'/*/*/')):
    m,c=(open(d+n+'.txt').read().split() for n in ('mame','core'))
    miss={i+1 for i,h in enumerate(c) if h not in m[max(0,i-12):i+13]}
    S={int(a[0]):a[1:] for a in (list(map(int,l.split())) for l in open(d+'split.txt'))}
    boot=[f for f in miss if f<=260]; late=sorted(miss-set(boot))
    nof=[f for f in late if f not in S]
    j=[f for f in late if f in S and S[f][1]==0]; k=[f for f in late if f in S and S[f][1]==1]
    r=[f for f in late if f in S and S[f][1]>1]
    pix=[f for f in r if S[f][3]==0]; hard=[f for f in r if S[f][3]>0]
    print(f"{d[len(H)+1:-1]:18s} ok {len(c)-len(miss)} boot {len(boot)} late {len(late)}: joined {len(j)} +1line {len(k)} rest {len(r)} (every pixel seen {len(pix)}, unseen {len(hard)}) nofile {len(nof)}")
    if hard: print('     ', ' '.join(f"{f}:{S[f][0]}/{S[f][1]}l/{S[f][3]}" for f in hard[:12]))
