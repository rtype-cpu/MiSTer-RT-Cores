#!/bin/bash
# on the VM: beam.sh <part> <parts> : records MAME again with every picture write, runs the core beside it, checks each dot
cd ~/bowl3d; mkdir -p beam; D="docker run --rm --network none --cpus 1 -u $(id -u):$(id -g) -v $PWD:/w -w /w --entrypoint nice jtsim-flip2"
i=0; for M in 0 1; do while read n f s d; do case $n in pins0) [ $M = 0 ] || continue; n=pins;; pins1) [ $M = 1 ] || continue; n=pins;; esac; d=${d%% *}; [ -n "$ONLY" ] && [ "$ONLY" != $n ] && continue
 i=$((i+1)); [ $((i % $2)) = $1 ] || continue; r=${n}_m$M; [ $M = 1 ] && export MAMEBIN=/w/mame_board || unset MAMEBIN
 ./core/sim/mame.sh $r $f $s $d > /dev/null < /dev/null; a=(); [ $s != - ] && a=(script=play/$s)
 $D core/sim/obj_cmp/tb rom.bin out/$r/m $M beam=beam/$r "${a[@]}" > beam/$r.cmp < /dev/null 2>&1
 $D core/sim/beam beam/$r out/$r/m rom.bin $M > beam/$r.txt < /dev/null 2>&1; rm -f beam/$r.px beam/$r.cw out/$r/m.raw; done < play/list.txt; done
