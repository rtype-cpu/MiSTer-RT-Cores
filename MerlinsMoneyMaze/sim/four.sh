#!/bin/bash
# four.sh : on the build VM: position changes, pauses during coin presses, dot clock, coin lengths
S='usejoy=1 in0=0xff in2=0x0f in3=0xff in4=0xf0'; R="docker run --rm --network none -v $PWD:/w -w /w --entrypoint python3 jtsim-flip2"
./vmrun.sh build board short; DOT=8 ./vmrun.sh build board
cat > four.txt <<X
moves|1050|board_short|$S nopic=1 moves=7
short_a|1300|board_short|$S nopic=1 script=play/short_a.txt
short_b|800|board_short|$S nopic=1 script=play/short_b.txt
pc0|2300|board_short|$S nopic=1 script=play/pcoins.txt
pc1|2300|board_short|$S nopic=1 script=play/pcoins.txt pauses=11 pgap=40
edge8|520|board8|$S moves=3
X
./jobs.sh 2 four.txt; for i in moves short_a short_b pc1 edge8; do echo "== $i"; cat out/$i/t.txt; done; cat out/short_a/credit.txt; echo; cat out/short_b/credit.txt; $R core/sim/same.py out/pc0/t out/pc1/t; tail -3 out/pc0/credit.txt; echo four done
