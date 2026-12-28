import sys
bad=0;tot=0;w=0
for i in sys.argv[2:]:
    a=[l.split()[:4] for l in open(f'{sys.argv[1]}/c{i}')]; b=[l.split()[:4] for l in open(f'{sys.argv[1]}/m{i}')]
    d=[k for k,(x,y) in enumerate(zip(a,b)) if x!=y]
    ra=open(f'{sys.argv[1]}/c{i}.ram','rb').read(); rb=open(f'{sys.argv[1]}/m{i}.ram','rb').read(); ra,rb=[x[10:316]+x[318:] for x in (ra,rb)]
    print(i,'passes',len(a),len(b),'writes',sum(int(x[1]) for x in b),'different',len(d),'first',(a[d[0]],b[d[0]]) if d else '-','ram','same' if ra==rb else 'DIFF')
