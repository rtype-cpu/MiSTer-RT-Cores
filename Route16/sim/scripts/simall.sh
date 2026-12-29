#!/bin/bash
# on the VM, in the simulation image: simall.sh <processors> <list> <frames> <every> <pixevery>; lines "set name [frames]"
cd /w; export N=$3 E=$4 X=$5
xargs -P $1 -L 1 bash -c 'D=$1; [ -s so/${D}_x/done ] && exit; mkdir so/${D}_x 2>/dev/null || exit; r=$0; case $r in spacecho*|speakhlp) r=${r}00;; esac; ROM=$r core/sim/run.sh $0 so/${D}_x ${2:-$N} frozen=$([ $X = 0 ] && echo 0 || echo 1) late=4 every=$E pixevery=$X script=scripts/$D.txt && date > so/${D}_x/done' < $2
