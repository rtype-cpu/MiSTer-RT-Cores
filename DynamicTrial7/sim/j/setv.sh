. sim/j/lib.sh; v=$1; core setv$v 1800 script=/w/play/setv.txt nv=/w/play/nv/sv$v.bin n0=-1 dump=10 pics=1; P=$(poke setv$v); echo "random start value $P"
NV=play/nv/sv$v.bin mame msetv$v 1804 ROMS=romsp SCRIPT=/m/play/setv.txt POKE=$P DUMP=1 PICS=1; $D /w/tools/memj.py setv$v msetv$v; $D /w/tools/prows.py setv$v msetv$v
python3 - <<P
S=163840; a=open("out/setv$v.mem","rb").read(); b=open("out/msetv$v.mem","rb").read()
print("credits core",[a[(f//10-1)*S+0x37d] for f in range(570,860,10)]); print("credits MAME",[b[(f-1)*S+0x37d] for f in range(570,860,10)])
P
