#!/bin/sh
# fill.sh <rom image> <folder>: tiles by chance in every place, upright and turned; every dot must be there, also in the first and last column
cd "$(dirname "$0")"; : > $2/none
for s in 0 1 2; do for t in 0 1; do obj_top2/tb $1 60 $2/f$s$t $2/none fill=1 dump=1 turn=$t short=$s; echo "Shorter Picture $s, turned $t"; python3 dotcmp.py $1 $2/f$s$t.dump; sed -n 3p $2/f$s$t.txt; done; done
