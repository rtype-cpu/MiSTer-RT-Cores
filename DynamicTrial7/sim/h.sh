# MAME races with the core's random start value and the inputs one picture later: memory and pictures at every frame
cd ~/dt7
for g in one two; do rm -rf out/nv_h$g; sim/mame.sh h$g 5600 ROMS=romsp SCRIPT=/m/play/${g}_1.txt POKE=0xe801 DUMP=1 PICS=1; done
