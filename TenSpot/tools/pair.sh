#!/bin/bash
# pair.sh name game frames [core options] : MAME and core with the same script (SCRIPT=play/x.txt) and compares them. On the VM in ~/tenspot
n=$1 g=$2 f=$3; shift 3; mkdir -p out/$n
{ [ -n "$KEEP" ] && [ -s out/$n/m.log ]; } || PICS=${PICS:-1} tools/cap.sh $n $g $f
docker run --rm --network none --cpus 1 --name tenspot_s_$n -u $(id -u):$(id -g) -e HOME=/tmp -v $PWD:/w -w /w --entrypoint nice jtsim-flip2 bash -c "core/sim/obj/${TB:-tq} rom.bin $f out/$n/c game=$g cmp=1 stars=out/$n/m.log pics=${PICS:-1} ${SCRIPT:+script=$SCRIPT} $* > out/$n/c.txt 2>&1; export SHOW=$SHOW; { echo == $n; cat out/$n/c.txt; tools/cmp out/$n/m out/$n/c; } > out/$n/cmp.txt"
cat out/$n/cmp.txt; [ -n "$KEEPRAM" ] && cp out/$n/c.ram out/$n/k.dat; [ -n "$SAVE" ] || rm -f out/$n/*.raw out/$n/*.ram
