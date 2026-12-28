. sim/j/new.sh; S=$1; F=$2
core snd_$S $F script=/w/play/$S.txt n0=-1 dump=10 ylog=1 wav=1 nvout=/w/out/snd_$S.nv; P=$(poke snd_$S); echo "random start value $P"
case $S in two*) M=two_mame;; *) M=one_mame;; esac
sed -i 's/-sound none/$SOUNDOPT/' sim/mame.sh; export SOUNDOPT="-sound none -wavwrite /m/out/msnd.wav"
mame msnd_$S $((F+4)) ROMS=romsp SCRIPT=/m/play/$M.txt POKE=$P BLINK=1840 DUMP=1 YLOG=1
$D /w/tools/memj.py snd_$S msnd_$S; $D /w/tools/yreg.py snd_$S.y msnd_$S.y; $D /w/tools/ycmp.py snd_$S.y msnd_$S.y; $D /w/tools/lev.py snd_$S.pcm msnd.wav
cmp out/snd_$S.nv out/nv_msnd_$S/dt7/eeprom && echo "settings memory after play the same as MAME's"
