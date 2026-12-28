import sys, numpy as np
from PIL import Image
# sheet.py raw out.png first step count [cols] [recsize]
f,o,s,st,n=sys.argv[1],sys.argv[2],*map(int,sys.argv[3:6]); c=int(sys.argv[6]) if len(sys.argv)>6 else 10; r=int(sys.argv[7]) if len(sys.argv)>7 else 0
a=np.memmap(f,np.uint8,'r'); R=360448+r; N=len(a)//R
im=Image.new('RGB',(256*c,352*((n+c-1)//c)))
for k in range(n):
    i=s+k*st
    if i>=N: break
    p=np.frombuffer(a[i*R:i*R+360448].tobytes(),np.uint32).reshape(256,352); rgb=np.stack([(p>>16)&255,(p>>8)&255,p&255],-1).astype(np.uint8)
    im.paste(Image.fromarray(np.rot90(rgb,-1)),((k%c)*256,(k//c)*352))
im.resize((im.width//2,im.height//2)).save(o)
