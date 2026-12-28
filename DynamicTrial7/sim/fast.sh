cd ~/dt7; D="docker run --rm --network none -u $(id -u) -v $HOME/dt7:/w -w /w/out jtsim-flip2 python3"
rm -rf out/nv_f1; sim/mame.sh f1 2500 ROMS=romsp SCRIPT=/m/play/one_1.txt POKE=0xe801 DUMP=1 BLINK=1840 | tail -3; $D /w/tools/race.py done1 f1 1900 2500 1 | cut -c1-260 | tail -16
