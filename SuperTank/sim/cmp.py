import sys,numpy as np
# cmp.py a b : frame alignment of two .vram dumps
a=np.fromfile(sys.argv[1]+'.vram',np.uint8).reshape(-1,24576);b=np.fromfile(sys.argv[2]+'.vram',np.uint8).reshape(-1,24576)
best=None
for off in range(-6,7):
    i=np.arange(max(0,-off),min(len(a),len(b)-off)); d=(a[i]!=b[i+off]).sum(1); 
    s=(d==0).mean(); best=max(best or (-1,),(s,off))
    print('off %d same %d/%d'%(off,(d==0).sum(),len(i)))
off=best[1];i=np.arange(max(0,-off),min(len(a),len(b)-off));d=(a[i]!=b[i+off]).sum(1)
bad=np.nonzero(d)[0];print('best',off,'bad frames',len(bad),[(int(i[x]),int(d[x])) for x in bad[:20]])
