. sim/j/lib.sh; export MARCH=haswell; rm -f sim/objchk/tb; CHK=1 SOUND=0 sim/build.sh; [ -x sim/objchk/tb ] || exit 1; OBJ=objchk core word 1 resets=0,4 rlat=1308 seed=4
