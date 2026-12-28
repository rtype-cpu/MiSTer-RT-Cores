"""workdiff.py <run folder> : work RAM bytes that differ (address, first frame, number of frames, first values)"""
import sys, numpy as np
N=0x880+0x100+0x2000; d=sys.argv[1]
a=np.fromfile(d+'/t.ram',np.uint8); b=np.fromfile(d+'/m.ram',np.uint8); n=min(len(a),len(b))//N
a=a[:n*N].reshape(-1,N)[:,0x980:]; b=b[:n*N].reshape(-1,N)[:,0x980:]
s=int(sys.argv[2]) if len(sys.argv)>2 else 80
q=a!=b
for x in np.nonzero(q[s:].any(0))[0][:40]:
    f=np.nonzero(q[s:,x])[0]+s; print(hex(0xe000+x),f[0],len(f),[(int(i),hex(a[i,x]),hex(b[i,x])) for i in f[:4]])
