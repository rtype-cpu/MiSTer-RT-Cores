cd ~/dt7; D="docker run --rm --network none -u $(id -u) -v $HOME/dt7:/w -w /w/out jtsim-flip2 python3"
for i in a b; do ( rm -rf out/nv_g$i; sim/mame.sh g$i 2500 ROMS=romsp SCRIPT=/m/play/one_$i.txt POKE=0xe801 DUMP=1 BLINK=1840 >/dev/null; for s in 0 1 2; do echo "$i shift $s"; $D /w/tools/race.py done1 g$i 2320 2500 $s | cut -c1-140; done ) > out/ab_$i.txt & done; wait; cat out/ab_?.txt
