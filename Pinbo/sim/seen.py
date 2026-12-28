"""seen.py core mame : are the pictures that differ from MAME those during which the program wrote to the picture's memory?"""
import sys, numpy as np
l=lambda p:(np.memmap(p+'.raw','<u4','r').reshape(-1,224,256),np.loadtxt(p+'.idx',int))
(a,i),(b,j)=l(sys.argv[1]),l(sys.argv[2]); w=np.loadtxt(sys.argv[1]+'.seen',int); T='turned' in sys.argv; n=min(len(i),len(j),len(w)); q=[0]*6; odd=[]
d=lambda x,y:((a[i[x]]&0xffffff)!=M(y)).any()
M=lambda y:(b[j[y]][::-1,::-1] if T else b[j[y]])&0xffffff
pre=[0]*4
for f in range(1,n-1):
    if w[f]==0:                                  # nothing changed on the way: it must be the picture MAME draws at the end of this frame
        e=d(f,f+1); q[2 if e else 0]+=1
        if e: odd.append(f)
    else:                                        # changed on the way: every line is of the picture before or after, or of a moment between
        x=a[i[f]]&0xffffff; A=(x==M(f)); B=(x==M(f+1)); L=A.all(1)|B.all(1)
        k=0 if A.all() or B.all() else 1 if L.all() else 2 if (A|B).all() else 3; pre[k]+=1
print('nothing written while the picture was drawn: %d pictures, %d equal to MAME in every dot, others %s'%(q[0]+q[2],q[0],odd))
print('written while it was drawn: %d pictures: %d equal to MAME\'s before or after the change, %d with every line from one of the two, %d with every dot from one of the two, %d with a state between'%(sum(pre),*pre))
