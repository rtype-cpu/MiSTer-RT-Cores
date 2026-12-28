#!/bin/bash
# on the build VM: more.sh play <view> | sound <view>    the long play run of p5.txt; the game's sound test with that station's two sound boards
cd ~/predators; k=$1; v=$2
R="docker run --rm --network none --cpus 1 -u $(id -u):$(id -g) -e HOME=/tmp -v $PWD:/w -w /w/core/sim predators-sim"
if [ $k = play ]; then
	[ -f out/boot21r/state.bin ] || $R obj21/tb /w/rom/predrt2.rom /w/out/boot21r 171 shots=0 saveat=170
	$R obj21/tb /w/rom/predrt2.rom /w/out/p5_$v 4260 log=1 rng=1 shots=10 view=$v load=/w/out/boot21r/state.bin script=/w/out/rt2m_p5/events.txt
elif [ $k = play8 ]; then
	[ -f out/boot28r_$v/state.bin ] || $R obj28/tb /w/rom/predrt2.rom /w/out/boot28r_$v 171 shots=0 saveat=170
	$R obj28/tb /w/rom/predrt2.rom /w/out/p58_$v 4260 log=1 wav=1 rng=1 shots=10 view=$v load=/w/out/boot28r_$v/state.bin script=/w/out/rt2m_p5/events.txt
else
	while [ ! -f out/m_sound/done ]; do sleep 3; done; [ -f out/boot28_$v/state.bin ] || $R obj28/tb /w/rom/pred.rom /w/out/boot28_$v 171 shots=0 saveat=170
	$R obj28/tb /w/rom/pred.rom /w/out/snd_$v 3780 log=1 wav=1 shots=0 view=$v load=/w/out/boot28_$v/state.bin script=/w/out/m_sound/events.txt
fi; touch out/more_$k$v.done
