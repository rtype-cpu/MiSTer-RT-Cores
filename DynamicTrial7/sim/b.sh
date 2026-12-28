cd ~/dt7; SOUND=0 sim/build.sh 3 | tail -3
nohup setsid sim/queue30.sh > /dev/null 2>&1 &
