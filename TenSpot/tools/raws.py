"""raws.py file.raw out.png every-th columns [first] : contact sheet of a .raw file, upright 4:3"""
import sys,numpy as np
from PIL import Image,ImageDraw
P=768*224*4; f=open(sys.argv[1],'rb'); e=int(sys.argv[3]); c=int(sys.argv[4]); i=int(sys.argv[5]) if len(sys.argv)>5 else 0; r=[]
while 1:
    f.seek(i*P); b=f.read(P)
    if len(b)<P: break
    a=np.frombuffer(b,np.uint8).reshape(224,768,4)[:,:,[2,1,0]]; m=Image.fromarray(np.ascontiguousarray(np.rot90(a,1))).resize((224,298)); ImageDraw.Draw(m).text((2,2),str(i),fill=(255,255,255)); r.append(m); i+=e
s=Image.new('RGB',(226*c,300*-(-len(r)//c)),(80,80,80)); [s.paste(m,(k%c*226,k//c*300)) for k,m in enumerate(r)]; s.save(sys.argv[2])
