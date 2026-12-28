#!/usr/bin/env python3
# quiet.py <log.gz>...: every quiet stretch over 2 s, with the main program's commands from 3 s before to its end; commands not taken
import gzip, sys, bisect
C=3072000
for p in sys.argv[1:]:
    v=None; cmd=[]; take=[]; sel={'9200':0,'9600':0}; r={}; tone=[]
    for l in gzip.open(p,'rt'):
        x=l.split()
        if len(x)!=4: continue
        c,a=int(x[1]),x[2]
        if x[0]=='m':
            if a=='8800': v=x[3]
            elif a=='8801' and int(x[3],16)&8: cmd.append((c,v))
        elif x[0]=='s':
            d=int(x[3],16)
            if a in sel:
                sel[a]=d
                if a=='9200' and d==14: take.append(c)
                continue
            k={'9000':'9200','9400':'9600'}.get(a)
            if k and sel[k]<6 and r.get((k,sel[k]))!=d: r[k,sel[k]]=d; tone.append(c)
    miss=[(round(c/C,2),v) for i,(c,v) in enumerate(cmd) if (j:=bisect.bisect(take,c-60))>=len(take) or take[j]>min(cmd[i+1][0] if i+1<len(cmd) else 1e18,c+60000)]
    print(p,'commands',len(cmd),'taken',len(take),'not taken',miss)
    for a,b in zip(tone,tone[1:]+[c]):
        if b-a>2*C: print(f'  quiet {a/C:.1f} to {b/C:.1f}:',' '.join(f'{c/C:.2f}:{v}' for c,v in cmd if a-0.7*C<c<b+0.05*C))
