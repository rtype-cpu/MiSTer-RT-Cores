. sim/j/lib.sh; export MARCH=haswell
SOUND=0 POINT=255 sim/build.sh 20; SOUND=1 POINT=255 ONAME=objps sim/build.sh; CHK=1 SOUND=0 sim/build.sh; ls -la sim/*/tb
