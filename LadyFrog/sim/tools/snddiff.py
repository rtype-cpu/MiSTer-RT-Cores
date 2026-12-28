"""snddiff.py <run folder> : where the sound writes part, and how the time difference grows"""
import sys
d=sys.argv[1]; rd=lambda p:[(int(t[0]),t[2],t[3]) for t in (l.split() for l in open(p)) if t[1]=='snd' and t[2] not in('c800','c801','ca00')]
a,b=rd(d+'/t.log'),rd(d+'/m.log'); n=min(len(a),len(b)); s=next((i for i in range(n) if a[i][1:]!=b[i][1:]),n); print(len(a),len(b),'equal to',s)
last=None
for i in range(s):
    x=round((a[i][0]-b[i][0])/8000,2)
    if last is None or abs(x-last)>0.05: print(i,round(b[i][0]/8e6,4),x,a[i][1:]); last=x
for i in range(max(0,s-6),min(n,s+14)): print(i,round(a[i][0]/8e6,5),a[i][1:],round(b[i][0]/8e6,5),b[i][1:])
