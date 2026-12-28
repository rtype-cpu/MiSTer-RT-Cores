#!/bin/bash
# suite.sh <ext|board> <jobs file> [parallel] : MAME and our board for every job, results in res/
cd ~/mgolf; k=$1; S=Arcade-MiniGolf_MiSTer/sim; export k S
[ $k = board ] && export IMAGE=mgolf-mamebuild MAMEBIN=/w/mgolf_mame
one() { n=$1; fr=$2; s=$3; d=$4; [ "$s" = - ] && a= || a="script=s/$s"; [ "$s" = - ] || s=s/$s
  [ -f runs/$n/done ] || { $S/run_mame.sh $n $fr $s $d > /dev/null; touch runs/$n/done; }
  ./tb.sh ${k}_fast $n $((fr - 5)) mame=runs/$n $a dsw=$d > /dev/null; echo "$n done"; }
export -f one
xargs -P ${3:-3} -L 1 bash -c 'one $0 $1 $2 $3' < $2 > suite_$k.log 2>&1; echo finished >> suite_$k.log
