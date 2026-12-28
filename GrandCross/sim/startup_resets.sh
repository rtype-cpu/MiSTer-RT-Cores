#!/bin/bash
# startup_resets.sh <game> <first seed> <last seed> <jobs at once> : resets in the first 205 pictures only, each run twice: with rs, and with rj
# (built with -DRST_JUNK=16'h4E72, another word left in the 68000 by the reset). Everything written must be the same.
export g=$1; cd "$(dirname "$0")"; mkdir -p out
one() { cd run_$g; for k in rs rj; do o=../out/${g}_${k}_$1; RESETS=$1 RFROM=1 RTO=205 LATR=40 DSW=0xffff ../$k ../$g.raw 100000 $o "" "" > $o.log 2>&1 && echo ok >> $o.log; done
 a=../out/${g}_rs_$1; b=../out/${g}_rj_$1; r=same; for f in /frames.txt /snd.txt /raster.txt /snd.s16 /nv.bin .log; do cmp $a$f $b$f || r=DIFFERENT; done; echo "$g $1 $r" > ../out/${g}_$1.same; }
export -f one; seq $2 $3 | xargs -P $4 -I{} bash -c 'one {}'; cat out/*.same; echo finished
