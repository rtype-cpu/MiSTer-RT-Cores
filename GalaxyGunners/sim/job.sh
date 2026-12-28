#!/bin/bash
# in a job of the queue, folder with core, roms, sim, zips: job.sh reset N SEED DELAY | hlock | hfree NAME SCRIPT DSW1 DSW2 | hdips
cd ~/galaxygunners; mkdir -p out; D="docker run --rm --init --network none -u $(id -u):$(id -g) -v $PWD:/w -e HOME=/tmp -e CCACHE_DISABLE=1"
mame(){ $D -w /tmp -e SET=galaxygnh -e DSW1=$4 -e DSW2=$5 -e SNAP=$6 -e RAM=1 -e COUNT=1 --entrypoint sh mame-trixie /w/sim/mame.sh $1 $2 $3; } # name frames script dsw1 dsw2 snap
sh_(){ $D -w /w --entrypoint bash jtsim-flip2 -c "$1"; }
$D --entrypoint /usr/games/mame mame-trixie -version > out/version.txt 2>&1; md5sum core/rtl/*.sv >> out/version.txt
case $1 in
reset) sh_ "sim/game/build.sh; cd sim/game; RESETS=$2,$3,$4,${5:-1} ./obj/tb rs$3 1 -" > out/reset_$3.txt 2>&1;;
hlock) sh_ "sim/lock/build.sh; sim/video/build.sh"; for s in long1 long2 coins; do n=4800; [ $s = coins ] && n=800; mame h_$s $n $s 0xff 0xf9 15
	sh_ "cd sim/lock; ROMS=/w/roms/hack/ ./obj/tb h_$s $s; cd ../video; ROMS=/w/roms/hack/ RSNAP=15 ./obj/tb /w/out/h_$s/m.ram /w/out/h_$s/m.raw 14 $((n-20)) 15 0" > out/hlock_$s.txt 2>&1; rm -f out/h_$s/m.ra*; done;;
hdips) sh_ "sim/lock/build.sh"; for x in $(cat sim/play/values); do a=0x${x%%:*}; b=0x${x##*:}; mame v 1100 dip $a $b 0; echo "$x $(sh_ "cd sim/lock; ROMS=/w/roms/hack/ VARS=4b90,282e,46c2,4e5c ./obj/tb v dip $a $b" | tr '\n' ' ')" >> out/hdips.txt; rm -rf out/v; done;;
snd) sh_ "sim/snd/build.sh"; for s in one two; do $D -w /tmp -e DSW1=0xff -e DSW2=0xf9 -e SNAP=0 --entrypoint sh mame-trixie /w/sim/mame.sh $s 4000 $s; for m in OLDWR=1 HOLD=1; do echo "## $s $m $2"; sh_ "cd sim/snd; $m $2 ./obj/tb $s 4000"; done; done > out/snd.txt 2>&1;;
start) for x in ${3:-1 2 3}; do sh_ "sim/start/build.sh $x; cd sim/start; for b in 1 2 4 8 512; do ./obj$x/tb \$b 2 400 $2; done; ./obj$x/tb 4 3 400 $2; ./obj$x/tb 512 2 0 $2 g; ./obj$x/tb 4 2 400 $2 g" > out/start_$x.txt 2>&1 & done; wait;;
pause) sh_ "sim/game/build.sh; cd sim/game; export HASH=1 SNAP=100000; ./obj/tb pa 1790 five & PAUSE=$2 ./obj/tb pb 1790 five; wait; cmp ../../out/pa.hash ../../out/pb.hash && echo SAME MEMORY; cut -d\  -f2- ../../out/pa.ym > /tmp/a; cut -d\  -f2- ../../out/pb.ym > /tmp/b; wc -l /tmp/a /tmp/b; cmp /tmp/a /tmp/b && echo SAME SOUND" > out/pause.txt 2>&1;;
coins) sh_ "sim/game/build.sh; cd sim/game; EDGE=1 SNAP=100000 COINS=$2 ${3:+HACK=1} ./obj/tb co$2 5000 -" > out/coins_$2.txt 2>&1;;
quartus) cp -r core build; cd build; sed -i "s/NUM_PARALLEL_PROCESSORS ALL/NUM_PARALLEL_PROCESSORS 3/; s/NAME SEED .*/NAME SEED $2/" Arcade-GalaxyGunners.qsf
	docker run --rm --init --network none -u $(id -u):$(id -g) -e HOME=/tmp -v $PWD:/w -w /w theypsilon/quartus-lite-c5:17.0.2 /opt/intelFPGA_lite/quartus/bin/quartus_sh --flow compile Arcade-GalaxyGunners > ../out/quartus_$2.txt 2>&1
	cp output_files/*.rbf output_files/*.sta.summary output_files/*.fit.summary ../out/;;
free) sh_ "OBJ=objh sim/game/build.sh"; $D -w /tmp -e DSW1=0xff -e DSW2=0xf9 -e SNAP=1 -e RAM=1 -e COUNT=1 --entrypoint sh mame-trixie /w/sim/mame.sh m_$2 2700 $2; sh_ "cd sim/game; MAME=m_$2 TOL=14 IGN=1 SYNC=740 SNAP=100000 ./objh/tb fr_$2 2500 $2" > out/free_$2.txt 2>&1; rm -f out/m_$2/m.ra*;;
hfree) sh_ "OBJ=objh sim/game/build.sh"; mame h_$2 4700 $3 $4 $5 1; sh_ "cd sim/game; HACK=1 MAME=h_$2 TOL=14 IGN=1 SYNC=740 SNAP=100000 ./objh/tb hf_$2 4400 $3 $4 $5" > out/hfree_$2.txt 2>&1; rm -f out/h_$2/m.ra*;;
esac; echo ALLDONE
