#!/usr/bin/env python3
"""collects the results of all runs in out/*.txt -> one line each"""
import re,sys,glob
R={}
for f in sys.argv[1:]:
    n=None
    for l in open(f):
        if l.startswith('== '): n=l.split()[1]; R[n]={}
        elif n and l.startswith('writes'): m=re.search(r'same (\d+) of (\d+)',l); R[n]['w']=(int(m[1]),int(m[2])); R[n]['f']=l.split('first different')[1].strip() if 'first different' in l else ''
        elif n and l.startswith('others'): m=re.search(r'same (\d+) of (\d+)',l); R[n]['w']=(int(m[1]),int(m[2])); R[n]['f']='' if m[1]==m[2] else 'DIFFERENT'
        elif n and re.match('RAM:|pictures:',l): m=re.search(r'(\d+)/(\d+) identical',l); w=re.search(r'worst (\d+)',l); R[n][l[0]]=(int(m[1]),int(m[2]),int(w[1]))
for n,r in sorted(R.items()):
    if 'p' in r: print(f"{n}: pictures {r['p'][0]}/{r['p'][1]} identical, worst of the others {r['p'][2]} of 172032 points; RAM {r['R'][0]}/{r['R'][1]}, at most {r['R'][2]} bytes; writes to latches and sound {r['w'][0]}/{r['w'][1]} the same in order {r['f']}")
    elif 'w' in r: print(n,r)
t=[r for r in R.values() if 'p' in r]
if t: print(f"{len(t)} runs: pictures {sum(r['p'][0] for r in t)}/{sum(r['p'][1] for r in t)}, RAM {sum(r['R'][0] for r in t)}/{sum(r['R'][1] for r in t)}, writes {sum(r['w'][0] for r in t)}/{sum(r['w'][1] for r in t)}")
