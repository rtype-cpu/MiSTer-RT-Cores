import sys,subprocess,numpy as np
from PIL import Image
def L(p):
    d=subprocess.run(f'zcat {p} 2>/dev/null',shell=True,capture_output=True).stdout; z=256*240*4
    return np.frombuffer(d[:len(d)//z*z],'<u4').reshape(-1,240,256)&0xffffff
a,b=L(sys.argv[1]+'/t.raw.gz'),L(sys.argv[1]+'/m.raw.gz')[:len(L(sys.argv[1]+'/t.raw.gz'))+8]
print(len(a)); f=lambda q:np.rot90(np.stack([q>>16&255,q>>8&255,q&255],-1).astype(np.uint8),-1); sh=[]
for i in range(len(a)):
    d=[(int((a[i]!=b[j]).sum()),j) for j in range(max(0,i-8),min(len(b),i+9))]; m=min(d)
    if i%max(1,len(a)//30)==0 or i>len(a)-3: print(i,m)
    if i%max(1,len(a)//6)==0: sh.append(np.vstack([f(a[i]),f(b[m[1]])]))
Image.fromarray(np.hstack(sh)).save(sys.argv[1]+'/peek.png')
