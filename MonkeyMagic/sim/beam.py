# beam.py <capture> <n> <ppm>: is each 8-dot piece of the core's picture n what MAME's memory held at record n-1 or n?
import sys
R=1040;d=open(sys.argv[1],'rb').read();n=int(sys.argv[2]);I=open('rom/img.bin','rb').read();t=I[0x1400:0x1a00]+b'\xff'*512;c=I[0x1a00:]
p=open(sys.argv[3],'rb').read()[-256*192*3:]
def cell(r,x8,y):
    f=r[8]>>3&1
    if f: x8=31-x8;y=191-y
    k=r[528+y//12*32+x8]&127;b=t[k*16+y%12];q=[(~b>>((i^4)))&1 for i in range(8)]
    col=~c[k|(r[8]>>6&1)<<7]&7
    q=[col if v else 0 for v in q]
    return q[::-1] if f else q
def ball(r):
    if r[10]==255: return set()
    x,y=r[10],(r[11]>>4)*12+(r[11]&15)
    if r[8]>>3&1: x,y=255-x,191-y
    return {(x+i,y+j) for i in range(4) for j in range(4)}
A=d[(n-1)*R:n*R];B=d[n*R:n*R+R];ba,bb=ball(A),ball(B);L={'cleared':[],'old':[],'new':[],'neither':[]};both=0
for y in range(192):
    for x in range(32):
        q=[(p[(y*256+x*8+i)*3]>127)|(p[(y*256+x*8+i)*3+1]>127)<<1|(p[(y*256+x*8+i)*3+2]>127)<<2 for i in range(8)]
        def m(r,bs): return [7 if (x*8+i,y) in bs else v for i,v in enumerate(cell(r,x,y))]
        a=q in(m(A,ba),m(A,bb));b=q in(m(B,bb),m(B,ba))
        if a and b: both+=1
        else: L['new' if b else 'old' if a else 'cleared' if not any(q) else 'neither'].append(y)
print(sys.argv[1],n,'same in both',both,*(f"{k} {len(v)} lines {min(v)}-{max(v)}" for k,v in L.items() if v))
