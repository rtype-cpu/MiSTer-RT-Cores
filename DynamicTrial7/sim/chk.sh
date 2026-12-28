cd ~/dt7; docker pause dt7_r_cpause
CHK=1 BREAK=1 SOUND=0 sim/build.sh; OBJ=objchk ROM=romp.bin sim/run.sh chkbad 4 rlat=11 | head -8 | cut -c1-200; tail -2 out/chkbad.txt
CHK=1 SOUND=0 sim/build.sh; OBJ=objchk ROM=romp.bin sim/run.sh chk0 4 | cut -c1-200;  OBJ=objchk ROM=romp.bin sim/run.sh chk1 4 rlat=11 | cut -c1-200
