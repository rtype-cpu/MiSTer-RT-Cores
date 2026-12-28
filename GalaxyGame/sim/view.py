# view.py out.png files...: each picture turned upright (vertical cw) and as a tube would show it
import sys
from PIL import Image
im=[]
for f in sys.argv[2:]:
    i=Image.open(f); i=i.resize((960,960),Image.BOX if 0 else Image.NEAREST).rotate(-90,expand=True); im.append(i)
W=sum(i.width+10 for i in im); s=Image.new('L',(W,im[0].height),60); x=0
for i in im: s.paste(i,(x,0)); x+=i.width+10
s.save(sys.argv[1])
