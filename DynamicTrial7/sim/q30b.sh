cd ~/dt7; export OBJ=obj0 ROM=romp.bin TMO=14000
while docker ps --format '{{.Names}}' | grep -q dt7_r_csetb; do sleep 5; done
Q=$(pgrep -f 'sim/queue30.sh'); [ -n "$Q" ] && kill $Q; docker stop -t 1 dt7_r_csetc
SOUND=0 sim/build.sh 3
sim/run.sh csetc 1500 script=/w/play/setc.txt nv=/w/out/msetc.nv dump=10 pics=1
sim/run.sh csx1 1720 script=/w/play/sx1.txt dump=10 pics=1 nvout=/w/out/csx1.nv
