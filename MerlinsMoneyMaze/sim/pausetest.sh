#!/bin/bash
# pausetest.sh : on the build VM, 36 s of play (the first game of the cab script, won) with and without random pauses
./vmrun.sh build board short; for i in 0 1 2; do echo $i; done | xargs -P 3 -I{} ./vmrun.sh tb pause{} 2200 board_short usejoy=1 in0=0xff in2=0x0f in3=0xff in4=0xf0 nopic=1 script=play/cab_f.txt pauses={} > /dev/null
for i in 1 2; do tail -1 out/pause$i/t.txt; docker run --rm --network none -v $PWD:/w -w /w --entrypoint python3 jtsim-flip2 core/sim/same.py out/pause0/t out/pause$i/t; done; echo pause done
