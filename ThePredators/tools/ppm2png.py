# ppm2png.py <out.png> <columns> files...   (turned a quarter counter-clockwise, as the player sees it)
import sys,zlib,struct
def rd(f):
    d=open(f,'rb').read(); p=d.split(b'\n',3); w,h=map(int,p[1].split()); return w,h,p[3]
def rot(w,h,d): # ccw
    return h,w,b''.join(d[(y*w+(w-1-X))*3:(y*w+(w-1-X))*3+3] for X in range(w) for y in range(h))
out,cols,fs=sys.argv[1],int(sys.argv[2]),sys.argv[3:]
im=[rot(*rd(f)) for f in fs]; w,h=im[0][0]+4,im[0][1]+4; rows=(len(im)+cols-1)//cols
b=bytearray(b'\x40'*(w*cols*3*h*rows))
for i,(iw,ih,d) in enumerate(im):
    for y in range(ih):
        o=((i//cols*h+y)*w*cols+i%cols*w)*3; b[o:o+iw*3]=d[y*iw*3:(y+1)*iw*3]
W,H=w*cols,h*rows; raw=b''.join(b'\0'+bytes(b[y*W*3:(y+1)*W*3]) for y in range(H))
c=lambda t,d:struct.pack('>I',len(d))+t+d+struct.pack('>I',zlib.crc32(t+d))
open(out,'wb').write(b'\x89PNG\r\n\x1a\n'+c(b'IHDR',struct.pack('>IIBBBBB',W,H,8,2,0,0,0))+c(b'IDAT',zlib.compress(raw))+c(b'IEND',b''))
