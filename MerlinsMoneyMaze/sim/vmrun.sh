#!/bin/bash
# on the build VM: vmrun.sh build mame|board | run <name> <frames> [-s script] [-i "in0 in1 in2 in3 in4"] [-t mame|board] [tb args] | tb <name> <frames> mame|board args
D="docker run --rm --network none -u $(id -u):$(id -g) -e HOME=/tmp -v $PWD:/w -w /w --cpus 1"
[ -f roms/rom.bin ] || $D --entrypoint python3 jtsim-flip2 core/sim/make_rom.py roms/merlinmm.zip roms/rom.bin
if [ "$1" = build ]; then $D -e J=1 -e DOT=${DOT:-2} --entrypoint sh jtsim-flip2 core/sim/build.sh $2 $3 > build_$2$3.log 2>&1; grep -E "rror" build_$2$3.log | cut -c1-200 | head; tail -1 build_$2$3.log | cut -c1-200; exit; fi
n=$2; fr=$3; o=out/$n; mkdir -p $o
if [ "$1" = tb ]; then T=$4; shift 4; $D --entrypoint core/sim/obj/tb_$T jtsim-flip2 roms/rom.bin $fr $o/t "$@" 2>&1 | tee $o/t.txt; exit; fi
shift 3; s=; I=(0xff 0xff 0xff 0xff 0xff); T=mame; M=0
while getopts s:i:t:m k; do case $k in m) M=1;; s) s=$OPTARG;; i) I=($OPTARG);; t) T=$OPTARG;; esac; done; shift $((OPTIND-1))
X=(); Y=(); [ -n "$s" ] && { X=(script=/w/play/$s); Y=(-e SCRIPT=/w/play/$s); }
for i in 0 1 2 3 4; do X+=(in$i=${I[$i]}); Y+=(-e IN$i=${I[$i]}); done
$D -e FRAMES=$fr -e OUT=/w/$o/m "${Y[@]}" -w /tmp --entrypoint /usr/games/mame mame-trixie merlinmm -rompath /w/roms -cfg_directory /tmp/c -nvram_directory /tmp/n -video none -sound none -nothrottle -skip_gameinfo -autoboot_delay 0 -autoboot_script /w/core/sim/mame_frames.lua -samplerate 48000 -wavwrite /w/$o/m.wav > $o/m.txt 2>&1
$D --entrypoint core/sim/obj/tb_$T$([ $M = 1 ] && echo _short) jtsim-flip2 roms/rom.bin $fr $o/t "${X[@]}" $([ $M = 1 ] && echo nopic=1) "$@" > $o/t.txt 2>&1
{ echo "== $n frames=$fr script=$s in=${I[*]} timing=$T $*"; cat $o/t.txt; $D --entrypoint python3 jtsim-flip2 core/sim/compare.py $o/t $o/m $o/pic.png; } 2>&1 | tee $o/result.txt
[ -n "$KEEP" ] || rm -f "${o:?}"/*.raw "${o:?}"/*.ram "${o:?}"/*.wav "${o:?}"/*.s16
