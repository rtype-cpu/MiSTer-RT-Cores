#!/bin/bash
# on the build VM: run.sh build | game name frames [script|-] [dsw1] [dsw2] [tb arguments]    NOMAME=1 KEEP=1 WAV=1
cd ~/pinbo; D="docker run --rm --network none -u $(id -u):$(id -g) -e HOME=/tmp -v $PWD:/w -w /w"
if [ "$1" = build ]; then
	for g in pinbo pinboa pinbos lasso; do z=$g; [ $g != lasso ] && z=pinbo; $D --entrypoint python3 jtsim-flip2 core/sim/make_rom.py $g roms/$z.zip roms/$g.bin || exit; done
	$D --cpus 4 --entrypoint sh jtsim-flip2 core/sim/build.sh roms/pinbo.bin roms/lasso.bin > build_sim.log 2>&1; grep -E "rror" build_sim.log | head -20; ls -la core/sim/obj/tb; exit
fi
g=$1; n=$2; fr=$3; s=${4:--}; L=0; d1=0x01; d2=0x0a; [ $g = lasso ] && { L=1; d1=0x81; d2=0; }
d1=${5:-$d1}; d2=${6:-$d2}; shift $(( $# < 6 ? $# : 6 )); mkdir -p out/$n; X=(); [ "$s" != - ] && { X=(script=out/$n/script); if [ -z "$NOMAME" ]; then awk '{$1 += 1; print}' play/$s; else cat play/$s; fi > out/$n/script; }   # an input set in MAME counts from the next frame
[ -z "$NOMAME" ] && { core/sim/mame.sh $g $n $fr $s $d1 $d2 & }
$D --cpus 1 --entrypoint core/sim/obj/tb jtsim-flip2 roms/$g.bin $fr out/$n/t lasso=$L dsw1=$d1 dsw2=$d2 "${X[@]}" "$@" > out/$n/t.txt 2>&1; wait
{ echo "== $n: $g, $fr frames, script $s, switches $d1 $d2 $*"; cat out/$n/t.txt; [ -z "$NOMAME" ] && $D --cpus 1 --entrypoint python3 jtsim-flip2 core/sim/compare_run.py out/$n/t out/$n/m $([ $L = 1 ] && echo lasso) $(echo "$*" | grep -o still) $(echo "$*" | grep -q flip=1 && echo turned); [ -z "$NOMAME" ] && [ -n "$SEEN" ] && $D --cpus 1 --entrypoint python3 jtsim-flip2 core/sim/seen.py out/$n/t out/$n/m $(echo "$*" | grep -q flip=1 && echo turned); } 2>&1 | tee out/$n/result.txt
[ -n "$KEEP" ] || rm -f out/$n/*.raw out/$n/*.ram
