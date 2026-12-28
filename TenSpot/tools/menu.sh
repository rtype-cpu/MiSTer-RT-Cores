#!/bin/bash
# menu.sh name frames [core options] : whole core with the menu board, SCRIPT=play/x.txt ; keeps the log and every EVERY-th picture
n=$1 f=$2; shift 2; mkdir -p out/$n
docker run --rm --network none --cpus 1 --name tenspot_m_$n -u $(id -u):$(id -g) -e HOME=/tmp -v $PWD:/w -w /w --entrypoint nice jtsim-flip2 bash -c "core/sim/obj/${TB:-tq} rom.bin $f out/$n/c waits=1 names=1 dsw=0x0310410410410400 every=${EVERY:-60} ram=${RAM:-0} ${SCRIPT:+script=$SCRIPT} $* > out/$n/c.txt 2>&1"
echo "== $n"; cat out/$n/c.txt; grep " m " out/$n/c.log | head -${L:-60}
