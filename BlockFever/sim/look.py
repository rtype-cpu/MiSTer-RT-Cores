import sys
R=1040
for name,n0 in (("p2",1385),("coins",362),("p2",1060)):
    d=open(f"cap/{name}.bin","rb").read()
    for n in range(n0-2,n0+3):
        r=d[n*R:n*R+R];p=d[(n-1)*R:n*R]
        print(name,n,"in",r[:5].hex(),"ports",r[8:12].hex(),"VRAM cells changed since last",sum(a!=b for a,b in zip(r[528:],p[528:])))
