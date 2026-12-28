#!/bin/bash
# two.sh: Space Stranger 1 and 2, own timing: two coins and Start 2P at different moments after power-on, nothing else pressed
cd ~/rotaryfighter; mkdir -p res/two; sim/dbuild.sh || exit 1
for g in 0 1; do for t in 5 30 60 120 180 240 300 600 1200 idle; do echo $g $t; done; done | xargs -P${P:-4} -L1 sh -c '
 t=$1; n=1800; [ $t = idle ] && t=300 n=9000; [ $t = 1200 ] && n=2400
 printf "%d coin 1\n%d coin 0\n%d coin 1\n%d coin 0\n%d start2 1\n%d start2 0\n" $t $((t+6)) $((t+30)) $((t+36)) $((t+90)) $((t+100)) > res/two/$0-$1.ev
 TO=7000 sim/tb.sh $0 - $n real=1 overlay=1 ev=res/two/$0-$1.ev out=res/two/$0-$1.ram pdir=res/two ppm= > res/two/$0-$1.log 2>&1'
python3 - <<'P'
import glob
R=4+8192+4
for f in sorted(glob.glob('res/two/*.ram')):
    d=open(f,'rb').read(); old=None; print('==',f)
    for n in range(len(d)//R):
        r=d[n*R+4:n*R+4+8192]; s=(r[0xeb],r[0x1ff],r[0x2ff],r[0xce],r[0xef],r[0xe9])
        if s!=old: print('  picture',n,'credits %02x lives %02x %02x two players %02x game %02x %02x'%s); old=s
P
rm -f res/two/*.ram
