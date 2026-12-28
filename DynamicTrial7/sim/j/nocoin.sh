# does a game start without a coin? MAME patched and original, then the core
. sim/j/lib.sh
mame cc 2500 ROMS=romsp SCRIPT=/m/play/one_mame.txt POKE=0xe801 BLINK=1840 DUMP=1
for r in romsp roms; do mame nc_$r 2500 ROMS=$r SCRIPT=/m/play/nocoin.txt POKE=0xe801 BLINK=1840 DUMP=1
python3 - $r <<'P'
import sys
S=163840; a=open('out/cc.mem','rb').read(); b=open(f'out/nc_{sys.argv[1]}.mem','rb').read(); R=[]
for f in (700,900,1300,1700,2000,2490):
    x=a[(f-1)*S:f*S]; y=b[(f-1)*S:f*S]; k=[i for i in range(0xff00) if x[i]!=y[i]]; R.append((f,'credits',x[0x37d],y[0x37d],'other bytes',len(k),[hex(i) for i in k[:8]]))
print(sys.argv[1],*R,sep='\n')
P
done
ROM=romp.bin core nocoin 2000 script=/w/play/nocoin.txt n0=-1 dump=10
python3 - <<'P'
S=163840; a=open('out/nc_romsp.mem','rb').read(); b=open('out/nocoin.mem','rb').read(); C={0x3de,0xd574,0xd578,0xd57a,0x484}; n=0;w=[]
for i in range(len(b)//S):
    f=(i+1)*10; y=b[i*S:i*S+0xff00]; m=min(sum(a[(f+s-1)*S+k]!=y[k] for k in range(0xff00) if k&~1 not in C) for s in range(4)); n+=m==0
    if m: w.append((f,m))
print('core without coins: %d of %d dumps the same as MAME'%(n,len(b)//S),w[:10])
P
