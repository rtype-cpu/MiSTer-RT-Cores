#!/bin/sh
# jobs.sh <list> <processors>   on the build VM, in the folder with core, roms, play and out: MAME and the simulation for each line of the list
#   name set frames script|- dsw|- p1|- p2|- [other settings of tb, as=board for the board's own rules without MAME]
# NR=2 the row of numbers that lets the later stages start (tb.cpp); KEEP=1 keeps the port writes of MAME
# MIMG image with MAME, MAME its path inside. Puzzle Star needs the MAME with tools/mame_pzlestar.patch. Pictures and memory of MAME are deleted after a run.
L=$1; P=$2; export NR=${NR:-1} KEEP;  export MIMG=${MIMG:-mame-trixie:latest} MAME=${MAME:-/usr/games/mame}
job() {
	n=$1; s=$2; f=$3; sc=$4; d=$5; a=$6; b=$7; shift 7; O=out/$n; rm -rf $O; mkdir -p $O; [ $s = pzlestar ] && x=0 || x=1
	[ $sc = - ] && sc= || sc=/w/play/$sc.txt; T=tb_mame; D=obj_mame; M="mame=/w/$O"; w="wav=1 norand=$NR"; for v in "$@"; do [ $v = as=board ] && { T=tb_board; D=obj_board; M=; w="wav=1 model=1"; }; done
	R="docker run --rm --network none --cpus 1 -u $(id -u):$(id -g) -e HOME=/tmp -v $PWD:/w -w /w"
	E=; [ $d != - ] && { E="$E -e DSW=$d"; w="$w dsw=$d"; }; [ $a != - ] && { E="$E -e P1=$a"; w="$w p1=$a"; }; [ $b != - ] && { E="$E -e P2=$b"; w="$w p2=$b"; }
	[ -n "$M" ] && $R $E -e NORAND=$NR -e MAME=$MAME -e FRAMES=$((f + 6)) -e SCRIPT=$sc --entrypoint sh $MIMG core/sim/run_mame.sh $s /w/roms /w/$O
	$R --entrypoint core/sim/$D/$T jtsim-flip2 /w/roms/$s.bin $f /w/$O/t $M ${sc:+script=$sc} sexy=$x more=1 $w "$@" > $O/tb.out 2>&1
	rm -f $O/pix.gz $O/ram.gz $O/vram.gz; [ -n "$KEEP" ] || rm -f $O/log.txt; echo "$n end $(date +%T)" >> $L.done
}
if [ -n "$JOB" ]; then job $JOB; exit; fi
: > $L.done; grep -v '^#' $L | grep . | xargs -d '\n' -P $P -I{} env JOB={} sh $0 $L $P > $L.log 2>&1
echo all >> $L.done
