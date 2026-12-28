# beam.py <capture> <n> <ppm>: is each character line of the core's picture n what MAME's memory held at record n-1 or n?
import sys
R=1040;d=open(sys.argv[1],'rb').read();n=int(sys.argv[2]);t=open('rom/tiles.bin','rb').read()+b'\xff'*1024
p=open(sys.argv[3],'rb').read()[-256*192*3:]
def cell(r,row,col,l,fl):
    if fl: row,col,l=15-row,31-col,11-l
    b=t[(r[528+row*32+col]&127)*16+l]^255
    return [(b>>(i if fl else 7-i))&1 for i in range(8)]
A=d[(n-1)*R:n*R];B=d[n*R:n*R+R];new=old=both=bad=0;lines=[]
for y in range(192):
    for c in range(32):
        q=[p[(y*256+c*8+i)*3]>127 for i in range(8)]
        a=q==cell(A,y//12,c,y%12,A[8]>>3&1);b=q==cell(B,y//12,c,y%12,B[8]>>3&1)
        if a and b: both+=1
        elif b: new+=1;lines.append(('new',y))
        elif a: old+=1;lines.append(('old',y))
        else: bad+=1;lines.append(('neither',y))
s={k:[y for q,y in lines if q==k] for k in('old','new','neither')}
print(sys.argv[1],n,'same in both',both,*(f"{k} {len(v)} lines {min(v)}-{max(v)}" for k,v in s.items() if v))
