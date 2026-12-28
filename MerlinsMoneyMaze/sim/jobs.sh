#!/bin/bash
# jobs.sh <parallel> <file> : on the build VM, each line "name|frames|tb|arguments" with the board's own timing
grep -v '^#' $2 | xargs -P $1 -d '\n' -I{} bash -c 'IFS="|" read n f t a <<< "{}"; ./vmrun.sh tb $n $f $t $a > /dev/null 2>&1; docker run --rm --network none -u $(id -u):$(id -g) -v $PWD:/w -w /w --entrypoint python3 jtsim-flip2 core/sim/credit.py out/$n/t > out/$n/credit.txt 2>&1; rm -f out/$n/*.s16'; echo jobs done
