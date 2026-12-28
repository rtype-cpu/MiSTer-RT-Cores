# lag.sh <core> <script> <first shift list> <from> : buttons from picture <from> on 0, 1, 2 later, compared two pictures later
cd ~/dt7; i=0
for s in 1 2 0; do i=$((i+1)); ( python3 tools/shift.py play/$2.txt play/w_$1_$s.txt $3 $4:$s; rm -rf out/nv_w_$1_$s; sim/mame.sh w_$1_$s 5602 ROMS=romsp SCRIPT=/m/play/w_$1_$s.txt POKE=0xe801 DUMP=1 FROM=5301 BLINK=1840 >/dev/null
python3 - $1 $s <<P
import sys
S=163840; n,s=sys.argv[1:]
c=open("out/%s.mem"%n,"rb");m=open("out/w_%s_%s.mem"%(n,s),"rb");r=[]
for f in range(5370,5601,10):
    c.seek((f//10-1)*S);a=c.read(0xff00);m.seek((f+2-5301)*S);b=m.read(0xff00);r.append((f,sum(x!=y for x,y in zip(a,b))))
    if f==5380: w=" ".join("%x:%02x%02x/%02x%02x"%(0x100000+i,a[i],a[i+1],b[i],b[i+1]) for i in range(0,0xff00,2) if a[i:i+2]!=b[i:i+2])[:300]
print("buttons",s,"later:",r,w)
P
rm out/w_$1_$s.mem ) & [ $i = 2 ] && wait; done; wait
