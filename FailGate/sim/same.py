import sys,filecmp
a,b=sys.argv[1:3]
for x in ("log","ram","idx","s16","st"):
    A,B=open(f"out/{a}/t.{x}","rb").read(),open(f"out/{b}/t.{x}","rb").read(); n=min(len(A),len(B))
    print(x,len(A),len(B),"identical" if A==B else "first difference at byte %d"%next((i for i in range(n) if A[i]!=B[i]),n))
import numpy as np
R=0x2A10; r=np.memmap(f"out/{b}/t.ram",np.uint8,"r").reshape(-1,R); print("credits at the end",r[-1,0xA10+0x356],"coin counts",sum(1 for l in open(f"out/{b}/t.log") if " cnt " in l and not l.endswith(" 00\n")))
