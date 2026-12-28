#!/bin/bash
# resets.sh <game> <jobs at once> : 60 single resets (30 in the first 205 pictures, 30 up to picture 700, with a coin and a started game),
# plus 12 with rtl/mem.sv and the SDRAM model. In the folder: rs and rsfull (tb_board from build_board.sh, plain and FULL=1, with
# RDW_TEST=0 and WORDCHECK), <game>.raw, run_<game> with the .mem files and prog.hex.
g=$1; cd "$(dirname "$0")"; mkdir -p out; export g
one() { s=$1; k=$2; if [ $s -le 30 ] ; then a=1; b=205; else a=205; b=700; fi
 [ $k = rsfull ] && s=$((s*2)) && { [ $s -le 30 ] || s=$((s+4)); }
 cd run_$g; RESETS=$s RFROM=$a RTO=$b LATR=40 DSW=0xffff ../$k ../$g.raw 100000 ../out/${g}_${k}_$s "" "290:1:100:6;370:0:8000:6;430:0:1010:12;470:0:1010:12;510:0:1010:12;550:0:1010:12;590:0:1010:12;630:0:1010:12;670:0:1010:12" > ../out/${g}_${k}_$s.log 2>&1 && echo ok >> ../out/${g}_${k}_$s.log; }
export -f one
{ for i in $(seq 1 60); do echo $i rs; done; for i in 1 2 3 4 5 6 31 32 33 34 35 36; do echo $i rsfull; done; } | xargs -P $2 -L 1 bash -c 'one $0 $1'
rm -f out/*/snd.s16 out/*/raster.txt; echo finished
