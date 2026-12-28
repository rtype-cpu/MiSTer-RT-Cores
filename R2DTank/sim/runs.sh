#!/bin/bash
# runs.sh <list of name:frames:every[:option]> : simulation of each run, 4 at a time (in sim/, results in ../../out)
one() { IFS=: read n l e x <<< "$1"; ./obj1/tb ../../roms/rom.bin $l ../../out/$n every=$e ram=1 script=scripts/$n.txt $x log=../../out/$n.log > ../../out/$n.txt; echo "== $n: $(python3 -I compare_run.py ../../ref/$n ../../out/$n)" > ../../out/$n.res; }
export -f one; printf '%s\n' "$@" | xargs -P 4 -I{} bash -c 'one {}'; echo done
