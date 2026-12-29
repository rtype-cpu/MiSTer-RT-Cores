# pics.py name out.png frame... : contact sheet, turned the way the player sees it
import sys,numpy as np
from PIL import Image
n,o,*fr=sys.argv[1:]; idx=[int(x) for x in open(f'out/{n}/m.idx')]
raw=np.memmap(f'out/{n}/m.raw',np.uint8,'r').reshape(-1,224,256,4)
ims=[Image.fromarray(np.array(raw[idx[int(f)]][:,:,2::-1])).rotate(90,expand=True) for f in fr]
W=min(6,len(ims)); H=-(-len(ims)//W); s=Image.new('RGB',(W*228,H*260))
for i,m in enumerate(ims): s.paste(m,(i%W*228,i//W*260))
s.save(o)
