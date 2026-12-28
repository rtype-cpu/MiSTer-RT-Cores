"""join.py play/oneN.txt F0 name.add out.txt : the base script up to F0, then the presses that were found; coins and starts as in the base"""
import sys
b,f0,a,o=sys.argv[1],int(sys.argv[2]),sys.argv[3],sys.argv[4]
r=[(int(f),p,int(v)) for f,p,v in map(str.split,open(b))]; e=[(int(f),p,int(v)) for f,p,v in map(str.split,open(a))]; end=max(x[0] for x in e)
r=[x for x in r if x[0]<=f0 or x[1]=='sys' or x[0]>end]+e+[(f0,'p1',255)]
open(o,'w').write(''.join(f'{f} {p} {v}\n' for f,p,v in sorted(r,key=lambda x:(x[0],x[1]!='sys')))); print(end)
