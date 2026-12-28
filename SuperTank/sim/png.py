import sys,numpy as np
from PIL import Image
# png.py dump out f1 f2 ...
a=np.fromfile(sys.argv[1]+'.vram',np.uint8).reshape(-1,3,8192)
P=[0x00,0x04,0x20,0x24,0x40,0x44,0x60,0x64]
pal=np.array([[255*(p>>2&1),255*(p>>5&1),255*(p>>6&1)] for p in P],np.uint8)
im=[]
for f in sys.argv[3:]:
    b=np.unpackbits(a[int(f)],axis=1).reshape(3,256,256); c=b[0]*4+b[1]*2+b[2]
    im.append(np.rot90(pal[c],-1))
Image.fromarray(np.hstack(im)).save(sys.argv[2])
