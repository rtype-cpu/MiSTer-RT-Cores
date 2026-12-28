#!/usr/bin/env python3
"""compare_mame_self.py: how much the sound writes of MAME differ from those of MAME when the
sound program starts 6 us later (cap.lua with SHIFT=1), next to core against MAME.
Folders: mf_<run> MAME, ms_<run> MAME with SHIFT=1, r1/<run>.log simulation."""
import difflib,sys
def V(f,end):
    r={}
    for l in open(f):
        t=l.split()
        if len(t)==3 and t[1][:3]=='ym_' and t[1] not in('ym_10','ym_11','ym_12','ym_14') and float(t[0])<end:
            a=int(t[1][3:],16);v=int(t[2],16); r.setdefault(v&7 if a==8 else a&7 if a>=32 else 'all',[]).append((a,v))
    return r
for n,e in(('attract',41.6),('play',59.9),('two',59.9),('flip',59.9)):
    o=[]
    M,S,C=V(f'mf_{n}/writes.log',e),V(f'ms_{n}/writes.log',e),V(f'r1/{n}.log',e)
    for nm,A,B in(('core/MAME',M,C),('MAME/MAME 6us later',M,S)):
        s=sum(sum(m.size for m in difflib.SequenceMatcher(None,A.get(k,[]),B.get(k,[]),False).get_matching_blocks()) for k in set(A)|set(B)); t=sum(max(len(A.get(k,[])),len(B.get(k,[]))) for k in set(A)|set(B))
        o.append(f'{nm}: {s} of {t} = {100*s/t:.1f}%')
    print(n,o)
