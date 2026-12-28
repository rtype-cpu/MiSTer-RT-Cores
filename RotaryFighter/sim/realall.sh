#!/bin/bash
# realall.sh: one minute each with the board's own timing, 3 at a time
cd ~/rotaryfighter; C1="300 coin 1;306 coin 0;340 start1 1;346 start1 0"; C2="300 coin 1;306 coin 0;330 coin 1;336 coin 0;345 start2 1;351 start2 0"
P=200,400,500,900,1300,1700,2100,2500,2900,3300,3590
{ echo "r1|2|bot:11;$C1;1500 coin 1;1506 coin 0|dsw=131"; echo "s0|0|bot:12;$C1;1500 service 1;1506 service 0|overlay=1"; echo "s1|1|bot:13;$C1|red=1"; echo "r2|2|bot:14;$C2|dsw=129 flip=1"; echo "s2|1|bot:15;$C2|dsw=153 red=1 flip=1"; echo "r3|2|bot:16;$C1|dsw=131"; } |
xargs -d '\n' -P3 -I{} bash -c 'IFS="|" read -r n g e k <<<"{}"; sim/real.sh $n $g 3600 "$e" '$P' $k'
