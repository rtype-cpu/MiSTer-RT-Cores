cd ~/dt7; while [ $(docker ps --format "{{.Names}}" | grep -c "dt7_") -gt 2 ]; do sleep 5; done; tools/quartus.sh 3 2 > q4.txt 2>&1
