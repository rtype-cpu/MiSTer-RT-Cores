# cmp.py <core folder> <mame folder> <station name>: compares every core picture with the MAME pictures near it, by content
# MAME raw: 32 bit BGRA/ARGB of the whole visible area
import sys,glob,re,os
c,m,st=sys.argv[1:4]; off=int(sys.argv[4]) if len(sys.argv)>4 else 0
def ppm(f): return open(f,'rb').read().split(b'\n',3)[3]
def raw(f):
    d=open(f,'rb').read(); r=bytearray(len(d)//4*3); r[0::3]=d[2::4]; r[1::3]=d[1::4]; r[2::3]=d[0::4]; return bytes(r)
M={int(re.search(st+r'(\d+)_',f)[1]):raw(f) for f in sorted(glob.glob(f'{m}/{st}*.raw'))}
ok=n=0
for f in sorted(glob.glob(f'{c}/f*.ppm')):
    a=ppm(f); k=int(os.path.basename(f)[1:6]); best=None
    for j,b in M.items():
        if abs(j-k-off)>12: continue
        d=0 if a==b else sum(a[i:i+3]!=b[i:i+3] for i in range(0,len(a),3))
        if best is None or d<best[0]: best=(d,j)
        if d==0: break
    n+=1; ok+=best is not None and best[0]==0; print(k,best)
print(f'{ok} of {n} pictures equal')
