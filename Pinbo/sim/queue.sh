#!/bin/bash
# on the build VM: queue.sh <file> [parallel] : one run a line (arguments of run.sh, may begin with KEEP=1 or WAV=1); finished ones are left out
cd ~/pinbo; mkdir -p out
grep -v '^#' $1 | xargs -d '\n' -P ${2:-3} -I{} bash -c 'l="{}"; v=(); while [[ $l == *=1\ * && ${l%% *} == *=1 ]]; do v+=("${l%% *}"); l=${l#* }; done; set -- $l; mkdir -p out/$2; [ -f out/$2/result.txt ] || env "${v[@]}" nice -n 5 core/sim/run.sh $l > /dev/null 2>&1'
echo done > $1.done
