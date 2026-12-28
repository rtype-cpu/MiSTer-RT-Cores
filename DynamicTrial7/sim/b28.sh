cd ~/dt7; SOUND=0 sim/build.sh 3 | tail -3
rm -f out/ctwo.*
OBJ=obj0 ROM=romp.bin TMO=20000 nohup setsid sim/run.sh ctwo 5600 script=/w/play/two2.txt dump=10 pics=1 fr=1 >/dev/null 2>&1 &
