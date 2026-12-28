#!/bin/bash
# self.sh name frames "options A" "options B" : two runs of the core compared with each other (REV=1: the second one upside down)
n=$1 f=$2; mkdir -p out/$n
docker run --rm --network none --cpus 1 --name tenspot_x_$n -u $(id -u):$(id -g) -e HOME=/tmp -e REV -v $PWD:/w -w /w --entrypoint nice jtsim-flip2 bash -c "core/sim/obj/${TB:-tq} rom.bin $f out/$n/m $3 > out/$n/m.txt; core/sim/obj/${TB:-tq} rom.bin $f out/$n/c $4 > out/$n/c.txt; echo == $n; cat out/$n/c.txt; cmp out/$n/m.log out/$n/c.log && echo logs with all times the same; tools/cmp out/$n/m out/$n/c"
[ -n "$SAVE" ] || rm -f out/$n/*.raw out/$n/*.ram
