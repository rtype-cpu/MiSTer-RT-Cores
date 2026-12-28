#!/bin/bash
cd ~/rotaryfighter; docker run --rm --cpus 2 -u $(id -u) -v $PWD:/w -w /w --entrypoint sim/mkcoin.sh jtsim-flip2 || exit 1
mkdir -p res; for x in "0 7" "0 8" "1 7" "1 8" "2 7" "2 8"; do for w in 0 1; do echo $x $w; done; done | xargs -P4 -L1 sh -c 'docker run --rm --cpus 1 -u $(id -u) -v $PWD:/w -w /w --entrypoint sim/objc/coin jtsim-flip2 rom/img$0.bin $0 $1 $2 > res/coin-$0-$1-$2.txt 2>&1'; echo finished
