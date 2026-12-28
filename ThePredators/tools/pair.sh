#!/bin/bash
# T=rt ROM=predrt BOOT=bootrt: with the test program of rngtest.py
# on the build VM: pair.sh <script> <frames> [core options]   MAME, then the core with the same input times, then both compared
cd ~/predators; S=$1; F=$2; shift 2; O=${T}m_$S; mkdir -p out/$O; N=(hawk falcon eagle condor); v=0; for a in $*; do case $a in view=*) v=${a#view=};; esac; done
[ -f out/$O/events.txt ] || docker run --rm --network none --cpus 1 -u $(id -u):$(id -g) -e HOME=/tmp -v $PWD:/w -w /w -e ROMS=roms$T -e PRED_RAW=1 -e PRED_LOG=out/$O/log.txt -e SNAPS=${SNAPS:-1} ${ONLY:+-e ONLY=$ONLY} -e FROM=165 -e SCRIPT=tools/scripts/$S.txt predators-sim tools/run_mame.sh out/$O $((F/60+1)) -wavwrite out/$O/a.wav -samplerate 48000 > /dev/null
tools/play.sh $F $O $*; python3 tools/cmplog.py out/c_$O/log.txt out/$O/log.txt 2.9; python3 tools/cmp.py out/c_$O out/$O ${N[$v]} > out/c_$O/cmp.txt; tail -1 out/c_$O/cmp.txt; grep -v "(0," out/c_$O/cmp.txt | head -12
