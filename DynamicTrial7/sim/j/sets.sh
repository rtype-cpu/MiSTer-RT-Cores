# what each value of the settings changes in MAME alone: b0 b1 of the settings memory
. sim/j/lib.sh; for R in romsp roms; do for v in 00.00 10.00 20.00 30.00 40.00 80.00 c0.00 00.01 00.02 00.03; do
python3 -c "
d=bytearray(open('play/nv/sv0.bin','rb').read()); d[0]=0x${v%.*}; d[1]=0x${v#*.}; open('out/x.nv','wb').write(d)"
NV=out/x.nv mame s_${R}_$v 1804 ROMS=$R SCRIPT=/m/play/setv.txt POKE=0xe801 DUMP=1 PICS=0
python3 - $R $v <<'P'
import sys
R,v=sys.argv[1:]; S=163840; a=open(f"out/s_{R}_00.00.mem","rb").read(); b=open(f"out/s_{R}_{v}.mem","rb").read()
out=[]
for f in (300,700,1000,1400,1790):
    x=a[(f-1)*S:f*S]; y=b[(f-1)*S:f*S]; k=[i for i in range(65536) if x[i]!=y[i]]; out.append((f,len(k),[hex(i) for i in k[:6]]))
print(R,v,"credits",[b[(f-1)*S+0x37d] for f in range(570,860,20)],"other bytes",out)
P
[ $v = 00.00 ] || rm -f out/s_${R}_$v.mem; done; done
