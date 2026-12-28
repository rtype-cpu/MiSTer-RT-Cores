import sys,glob
from PIL import Image
f=sorted(glob.glob(sys.argv[1]+'/*.bgra'));k=max(1,len(f)//30+(len(f)%30>0));f=f[::k][:30]
s=Image.new('RGB',(2400,768))
for i,x in enumerate(f):
    im=Image.frombuffer('RGBA',(256,240),open(x,'rb').read(),'raw','BGRA',0,1).convert('RGB').rotate(-90,expand=True)
    s.paste(im,((i%10)*240,(i//10)*256))
s.save(sys.argv[2])
