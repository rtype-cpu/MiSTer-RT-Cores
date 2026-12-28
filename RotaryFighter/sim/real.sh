#!/bin/bash
# real.sh <name> <game> <frames> <events;..|bot:seed> <pictures> [k=v]: run with the board's own timing, results in real/<name>
cd ~/rotaryfighter; n=$1 g=$2 f=$3 e=$4 p=$5; shift 5; D=real/$n; mkdir -p $D; IFS=';' read -ra E <<<"$e"; : > $D/ev
for x in "${E[@]}"; do case $x in bot:*) awk -v s=${x#bot:} -v f=$f 'BEGIN{srand(s);for(i=400;i<f;){d=int(rand()*5);l=d<2;r=d==2||d==3;print i,"left",l;print i,"left2",l;print i,"right",r;print i,"right2",r;k=8+int(rand()*50);for(j=0;j<k;j+=8){print i+j,"fire",1;print i+j,"fire2",1;print i+j+4,"fire",0;print i+j+4,"fire2",0}i+=k}}' >> $D/ev;; *) echo $x >> $D/ev;; esac; done
sort -n -s -k1,1 $D/ev -o $D/ev
TO=900 sim/tb.sh $g - $f real=1 ev=$D/ev ppm=$p pdir=$D s16=$D/a.s16 "$@" > $D/log.txt 2>&1; cat $D/log.txt
