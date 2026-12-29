"""events.py dir : sound commands with their frame, core against MAME, for runs with the core's own timing"""
import sys,difflib
def ev(p):
    c=[];f=0
    for l in open(p,errors='replace'):
        w=l.split()
        if len(w)>3:
            f+=w[1]=='frame'
            if w[1]=='cmd': c.append((f,w[3]))
    return c
m,t=(ev(f'{sys.argv[1]}/{p}.log') for p in'mt')
a,b=[x[1] for x in m],[x[1] for x in t];same=0;off=[]
for q in difflib.SequenceMatcher(None,a,b,autojunk=False).get_opcodes():
    if q[0]=='equal': off+=[t[q[3]+i][0]-m[q[1]+i][0] for i in range(q[2]-q[1])]
    else: print(q[0],'MAME',m[q[1]:q[2]],'core',t[q[3]:q[4]])
print(len(m),len(t),'in common',len(off),'frame difference',{k:off.count(k) for k in sorted(set(off))})
