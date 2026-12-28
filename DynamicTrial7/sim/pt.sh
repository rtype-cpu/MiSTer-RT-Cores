#!/bin/bash
# pt.sh line... : short runs with the reset at these lines, against MAME (which line gives the same start?)
cd ~/dt7; for p in "$@"; do POINT=$p SOUND=0 sim/build.sh >/dev/null; done; for p in "$@"; do OBJ=objp$p ROM=romp.bin sim/run.sh pt$p 60 dump=10 n0=${N0:-0} >/dev/null & done; wait
for p in "$@"; do echo "-- $p"; docker run --rm --network none -v $HOME/dt7:/w -w /w/out jtsim-flip2 python3 /w/tools/mdiff.py pt$p mone 10 60 | cut -c1-330; done
