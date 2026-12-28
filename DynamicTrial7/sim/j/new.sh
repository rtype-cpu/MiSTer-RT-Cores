# a fresh model with sound for the job itself
. sim/j/lib.sh; export MARCH=haswell; rm -f sim/objps/tb; SOUND=1 POINT=255 ONAME=objps sim/build.sh; [ -x sim/objps/tb ] || exit 1; export OBJ=objps
