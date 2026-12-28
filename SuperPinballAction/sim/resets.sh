#!/bin/sh
# in the folder with core and roms: resets.sh build | resets.sh seed cycles [frames]
# X=break=1 shows that wrong words are found
D="docker run --rm --init --network none -u $(id -u):$(id -g) -v $PWD:/w -e HOME=/tmp"; mkdir -p out
if [ "$1" = build ]; then
	$D -w /w --entrypoint sh jtsim-flip2 core/sim/build.sh /w/roms/spbactn.bin > out/build.log 2>&1
	grep -E "rror" out/build.log; ls -l core/sim/obj_board/tb; exit
fi
$D -w /w/core/sim --entrypoint /w/core/sim/obj_board/tb jtsim-flip2 /w/roms/spbactn.bin ${3:-9000} /w/out/r$1 rrst=$1 cycles=$2 rmem=$1 words=1 pix=0 ram=0 snd=0 $X > out/r$1.txt 2>&1
cat out/r$1.txt; rm -f out/*.gz out/*.s16 out/*.log.gz
