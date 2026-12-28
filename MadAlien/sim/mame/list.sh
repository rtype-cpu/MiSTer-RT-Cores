#!/bin/bash
# list.sh JOBS: all the runs whose counts are in the README, JOBS at a time. See run.sh for W and MAME
H=$(cd "$(dirname "$0")" && pwd); export H; P=${PY:-python3}; mkdir -p "$W/out"
$P $H/play.py 1 5000 1 > $W/r1.txt; $P $H/play.py 2 5000 2 > $W/r2.txt
{
	for s in madalien madaliena madalienb; do
		echo "X=freeze=1 $H/run.sh two_$s $s 5000 64 r2.txt 50"
		echo "X=freeze=1 $H/run.sh one_$s $s 5000 0 r1.txt 50"
	done
	for d in 21 46 63; do echo "X=freeze=1 $H/run.sh dip${d} madalien 1500 $d r1.txt 25"; done
	echo "ROT=1 X='freeze=1 flip=1' $H/run.sh flip madalien 3000 64 r2.txt 50"
	for s in madalien madaliena; do echo "KEEP=1 X=mix=1 $H/run.sh mix_$s $s 1500 0 r1.txt 5000; { $P $H/order.py out/mix_$s out/mix_${s}_c; $P $H/sound.py out/mix_$s out/mix_${s}_c; } > out/mix_$s.snd"; done
	for s in madalien madaliena; do echo "LIVE=1 X=freeze=1 $H/run.sh coins_$s $s 520 0 $H/coins.txt 20"; done
	echo "$H/run.sh moving_madalien madalien 3500 0 r1.txt 25"; echo "$H/run.sh moving_madaliena madaliena 3500 64 r2.txt 25"
	for s in madalien madaliena madalienb; do echo "X=freeze=1 $H/run.sh demo_$s $s 5000 0 none 50"; done
} | xargs -d '\n' -P ${1:-2} -I{} bash -c 'exec > /dev/null 2>&1; cd $W; {}'
cd $W/out; { ${MAME:-/usr/games/mame} -version; cat *.res; for i in *.snd; do echo "== $i"; cat $i; done; } > ../summary.txt
