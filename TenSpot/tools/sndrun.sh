#!/bin/bash
# sndrun.sh game frames : sound of MAME and core with the same play script, 48 kHz
g=$1 f=$2 n=snd$1; mkdir -p out/$n
SCRIPT=play/play_$g.txt SND="-wavwrite /w/out/$n/m.wav -samplerate 48000" PICS=0 RAM=0 tools/cap.sh $n $g $f
docker run --rm --network none --cpus 1 --name tenspot_s_$n -u $(id -u):$(id -g) -e HOME=/tmp -v $PWD:/w -w /w --entrypoint nice jtsim-flip2 core/sim/obj/tb rom.bin $f out/$n/c game=$g cmp=1 stars=out/$n/m.log pics=0 ram=0 wav=1 script=play/play_$g.txt > out/$n/c.txt 2>&1
echo "== $n"; python3 tools/snd.py out/$n/m.wav out/$n/c.pcm
