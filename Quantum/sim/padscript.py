# padscript.py <pad script>: lines "seconds button seconds_held" (right left down up s1 s2 c1 c2) to a script for tb/loops.lua,
# with the pad's speed curve of controls.sv (normal speed)
import sys
ev=[];R=1476.6;D={'right':('hr',1),'left':('hr',-1),'up':('vr',1),'down':('vr',-1)}
for l in open(sys.argv[1]):
    l=l.split('#')[0].split()
    if len(l)<3: continue
    t,k,d=float(l[0]),l[1],float(l[2])
    if k in D:
        n,s=D[k]; i=0
        while i<8 and i*.0163<d: ev.append((t+i*.0163,n,s*round((16+6*i)*.75*R/256))); i+=1
        if d>.13: ev.append((t+.13,n,s*277))
        ev.append((t+d,n,0))
    else: ev+=[(t,k,1),(t+d,k,0)]
for e in sorted(ev,key=lambda e:e[0]): print('%.3f %s %d'%e)
