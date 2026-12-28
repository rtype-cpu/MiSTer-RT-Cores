cd ~/dt7; while docker ps --format '{{.Names}}' | grep -q dt7_r_chklong; do sleep 10; done
docker pause dt7_r_cpause
SOUND=1 sim/build.sh 2 > out/bsnd.log 2>&1
OBJ=obj ROM=romp.bin TMO=20000 sim/run.sh csnd 1600 script=/w/play/one.txt wav=1 ylog=1 >/dev/null
tools/quartus.sh 3 2 > q3.txt 2>&1
docker unpause dt7_r_cpause
