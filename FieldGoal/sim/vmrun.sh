#!/bin/bash
# on the build VM: vmrun.sh build | mame name set frames [script|-] [in0 in1 hex] | cmp name set frames [script|-] [in0 in1] | quartus seed processors
cd ~/fgoal; D="docker run --rm --network none --label job=fgoal -u $(id -u):$(id -g) -e HOME=/tmp -v $PWD:/w -w /w"
case $1 in
build) $D --cpus 4 --entrypoint sh jtsim-flip2 core/sim/build.sh ${*:2}; exit;;
mame|cmp)
	n=$2; g=$3; fr=$4; s=${5:--}; i0=${6:-5d}; i1=${7:-3f}; mkdir -p out/$n/cfg
	python3 - $g $i0 $i1 > out/$n/cfg/$g.cfg <<'P'
import sys
g,a,b=sys.argv[1],int(sys.argv[2],16),int(sys.argv[3],16)
print(f'<mameconfig version="10"><system name="{g}"><input>')
for t,v,l in (('IN0',a,[(64,64),(32,0),(24,24),(7,5)]),('IN1',b,[(64,0),(32,32),(16,16),(1,1)])):
    for k,d in l: print(f'<port tag=":{t}" type="DIPSWITCH" mask="{k}" defvalue="{d}" value="{v&k}" />')
print('</input></system></mameconfig>')
P
	e=(-e FRAMES=$fr -e OUT=/w/out/$n/m -e EVERY=${EVERY:-4}); [ -n "$AUTO" ] && e+=(-e AUTO=$AUTO); sa=(); [ "$s" != - ] && { e+=(-e SCRIPT=/w/play/$s); sa=(script=/w/play/$s); }
	$D --cpus 1 "${e[@]}" -w /tmp mame-trixie /usr/games/mame $g -rompath /w/roms -cfg_directory /w/out/$n/cfg -nvram_directory /tmp/n -video none -sound none -nothrottle -skip_gameinfo -autoboot_delay 0 -autoboot_script /w/core/sim/mame.lua > out/$n/m.txt 2>&1
	[ $1 = mame ] && { tail -3 out/$n/m.txt; ls -la out/$n; exit; }
	{ [ "$s" != - ] && cat play/$s; cat out/$n/m.play; } | sort -s -n -k1 > out/$n/all.txt; sa=(script=/w/out/$n/all.txt)
	$D --cpus 1 --entrypoint core/sim/obj_mame/tb jtsim-flip2 roms/$g.bin $fr out/$n/m every=${EVERY:-4} in0=$i0 in1=$i1 "${sa[@]}" 2>&1 | tee out/$n/result.txt
	[ -n "$KEEP" ] || rm -f out/$n/m.{raw,ram}.gz; exit;;
quartus)
	S=${2:-1}; N=${3:-4}; B=build_s${S}_$(date +%m%d%H%M); mkdir $B || exit 1; rsync -a --exclude sim --exclude mra core/ $B/; cd $B
	sed -i "s/NUM_PARALLEL_PROCESSORS ALL/NUM_PARALLEL_PROCESSORS $N/; s/NAME SEED .*/NAME SEED $S/" *.qsf; date > build.start
	docker run --rm --name fgoal_q_$S --label job=fgoal --network none --cpus $N -u $(id -u):$(id -g) -e HOME=/tmp -v $PWD:/w -w /w theypsilon/quartus-lite-c5:17.0.2 /opt/intelFPGA_lite/quartus/bin/quartus_sh --flow compile Arcade-FieldGoal > build.log 2>&1
	date > build.end; echo $B; cat build.start build.end; grep -E "^ *(Error|Critical Warning)" build.log | head -30; ls -la output_files/*.rbf; grep -B1 -E "Slack : -" output_files/*.sta.summary; grep -E "Logic util|block memory|RAM Blocks|DSP" output_files/*.fit.summary; grep -A1 "Setup.*general" output_files/*.sta.summary;;
esac
