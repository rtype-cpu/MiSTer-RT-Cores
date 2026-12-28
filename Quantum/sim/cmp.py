# cmp.py <MAME folder> <simulation folder>: memory at every watchdog write of the main program
import sys
SKIP=set(int(x,16)-0x1B000 for x in (sys.argv[3].split(',') if len(sys.argv)>3 else []))  # bytes to leave out
STACK=0x26C  # 1B000-1B26B is the stack
def rd(d):
    t=[l.split() for l in open(d+'/loops.txt')]; b=open(d+'/loops.bin','rb').read(); n=min(len(t),len(b)//16384)
    return t[:n],[b[i*16384:(i+1)*16384] for i in range(n)]
a,A=rd(sys.argv[1]); b,B=rd(sys.argv[2]); n=min(len(a),len(b))
same=vs=0; shown=0; dtm=0; bad={}
for i in range(n):
    dtm=max(dtm,abs(float(a[i][0])-float(b[i][0])))
    d=[k for k in range(16384) if A[i][k]!=B[i][k] and k>=STACK and k not in SKIP] if A[i]!=B[i] else []
    for k in d: bad[k&~1]=bad.get(k&~1,0)+1
    same+=not d; vs+=A[i][8192:]==B[i][8192:]
    if (d or a[i][1:]!=b[i][1:]) and shown<6:
        shown+=1; print(i,a[i],b[i],len(d),' '.join('%05X:%02X/%02X'%((0x1B000+k if k<8192 else 0x800000+k-8192),A[i][k],B[i][k]) for k in d[:12]))
print('%s: %d points of %d/%d compared to %s s: all memory equal at %d, vector memory equal at %d, largest time difference %.1f us'%(sys.argv[2],n,len(a),len(b),b[n-1][0],same,vs,dtm*1e6))
print('most often different:',' '.join('%05X(%d)'%((0x1B000+k if k<8192 else 0x800000+k-8192),v) for k,v in sorted(bad.items(),key=lambda q:-q[1])[:16]))
