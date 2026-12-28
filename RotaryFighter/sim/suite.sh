#!/bin/bash
# suite.sh [name filter]: MAME capture and comparison of every test, 4 at a time, results in res/
cd ~/rotaryfighter; mkdir -p res ev
if [ "$1" = one ]; then IFS='|' read -r n g f bot e <<<"$2"
 v=(PIX=20); [ -n "$bot" ] && v+=(BOT=$bot BOT0=${B0:-380})
 : > ev/$n; IFS=';' read -ra E <<<"$e"; for x in "${E[@]}"; do echo $x >> ev/$n; done; v+=(EV=/w/ev/$n)
 r=(sstrangr sstrangr2 rotaryf); [ -s cap/$n.bin ] || sim/mcap.sh ${r[$g]} $n $f "${v[@]}" >/dev/null
 TO=600 sim/tb.sh $g cap/$n.bin $f pk=20 > res/$n.txt 2>&1; tail -1 res/$n.txt; exit; fi
L=()
C1="300 coin 1;306 coin 0;340 start1 1;346 start1 0"
C2="300 coin 1;306 coin 0;330 coin 1;336 coin 0;345 start2 1;351 start2 0"
for g in 0 1; do p=s$g
 L+=("$p-demo|$g|3000||" "$p-play1|$g|3600|1|$C1" "$p-play2|$g|3600|2|$C1" "$p-two-upright|$g|4500|3|$C2" "$p-two-cocktail|$g|4500|4|0 cab 0;$C2")
 for d in "extra 0" "extra 2" "extra 3" "lives 4" "bonus 0" "d10 0"; do L+=("$p-dip-${d/ /-}|$g|3000|5|0 $d;$C1"); done
 L+=("$p-service|$g|1500||60 test 1;200 fire 1;210 fire 0;220 left 1;230 left 0;240 right 1;250 right 0;260 fire2 1;270 fire2 0;280 left2 1;290 left2 0;300 right2 1;310 right2 0;320 start1 1;330 start1 0;340 start2 1;350 start2 0;360 coin 1;370 coin 0;400 extra 2;420 lives 4;440 bonus 0;900 test 0")
 L+=("$p-coins|$g|2400||100 coin 1;106 coin 0;200 coin 1;230 coin 0;400 coin 1;520 coin 0;700 start1 1;710 start1 0;1500 coin 1;1506 coin 0")
done
L+=("s1-dip-fast|1|3000|5|0 fast 2;$C1")
g=2; p=r
L+=("$p-demo|$g|3000||" "$p-play1|$g|3600|1|$C1" "$p-play2|$g|3600|2|$C1" "$p-two-upright|$g|4500|3|$C2" "$p-two-cocktail|$g|4500|4|0 dsw 2;$C2")
for d in 129 1 128 4 8 16 32 64 96 112; do L+=("$p-dip-$d|$g|3000|5|0 dsw $d;300 coin 1;306 coin 0;310 coin 1;316 coin 0;340 start1 1;346 start1 0"); done
L+=("$p-coins|$g|2400||100 coin 1;106 coin 0;200 coin 1;230 coin 0;400 coin 1;520 coin 0;700 start1 1;710 start1 0;1500 coin 1;1506 coin 0")
printf '%s\n' "${L[@]}" | grep -- "${1:-.}" | xargs -d '\n' -P${P:-4} -n1 sim/suite.sh one > res/all.txt 2>&1; echo done >> res/all.txt
