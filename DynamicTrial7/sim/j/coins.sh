. sim/j/lib.sh; for r in rom romp; do ROM=$r.bin; core coin$1_$r 1110 script=/w/play/coin$1.txt n0=-1 dump=10
python3 - <<P
d=open("out/coin$1_$r.mem","rb").read(); S=163840; l=0
for i in range(50,len(d)//S):
    v=d[i*S+0x37d]
    if v!=l: print("$1 $r credits",v,"picture",i*10+10); l=v
P
done
