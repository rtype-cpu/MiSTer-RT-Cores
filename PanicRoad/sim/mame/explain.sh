#!/bin/bash
# explain.sh run frames script dsw1 dsw2 : each picture of the core against MAME with its processor -8 to 8 clocks (of 133,333) slower in each picture.
# A picture is explained if one of these recordings of MAME has it, or has it with a text or sprite one step earlier or later.
cd ~/panicr; r=$1; export COL=1; case $r in g_*) export SET=panicrg;; esac; D="docker run --rm --label panicr --network none -u $(id -u):$(id -g) -v $PWD:/w -w /w --cpus 1"
mkdir -p out/$r/st; $D -e S=out/$r/st/0.npy --entrypoint python3 jtsim-flip2 sim/unequal.py $r > out/$r/explain.txt
one() { l=$1; LAGE=$l sim/mame.sh x_${r}_$l $f $s $d1 $d2; $D -e S=out/$r/st/$l.npy -e M=out/x_${r}_$l/m --entrypoint python3 jtsim-flip2 sim/unequal.py $r | sed "s/^/lag $l: /" >> out/$r/explain.txt; rm -rf out/x_${r}_$l; }
f=$2; s=$3; d1=${4:-0xbf}; d2=${5:-0xbe}; for l in ${LAGS:-1 2 3 4 5 6 8 -1 -2 -4}; do one $l; done
$D --entrypoint python3 jtsim-flip2 -c "
import glob,numpy as np
F=glob.glob('out/$r/st/*.npy'); a=np.array([np.load(x) for x in F]); m=a.max(0); z=np.load('out/$r/st/0.npy'); n=len(m)-2
print('$r: pictures',n,'equal to MAME',int((z[2:]==2).sum()),'one step early or late',int((z[2:]==1).sum()),'equal to MAME with another speed',int(((z<1)&(m==2))[2:].sum()),'the same one step early or late',int(((z<1)&(m==1))[2:].sum()),'not explained',int((m==0).sum()),np.flatnonzero(m==0)[:10].tolist())" | tee -a out/$r/explain.txt
