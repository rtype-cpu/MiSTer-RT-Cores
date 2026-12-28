#!/bin/bash
# score.sh [one line]: score put just under each limit in MAME and in the core at the same picture; both must then do the same
cd ~/rotaryfighter; mkdir -p cap ev res
if [ -n "$1" ]; then IFS='|' read -r n g f bot e <<<"$1"; r=(sstrangr sstrangr2 rotaryf); tr ';' '\n' <<<"$e" > ev/$n
 sim/mcap.sh ${r[$g]} $n $f PIX=20 BOT=$bot BOT0=380 EV=/w/ev/$n >/dev/null
 TO=900 sim/tb.sh $g cap/$n.bin $f pk=20 pokes=ev/$n > res/$n.txt 2>&1; echo "$n $(tail -1 res/$n.txt)"; exit; fi
C1="300 coin 1;306 coin 0;340 start1 1;346 start1 0"; C2="300 coin 1;306 coin 0;330 coin 1;336 coin 0;345 start2 1;351 start2 0"
S() { echo "1059 w20F8 153;1059 w20F9 $1"; }   # score n990 is held as n, 99
{ for g in 0 1; do p=s$g
 echo "$p-bonus1000-at-0990|$g|2400|1|$C1;$(S 0)"; echo "$p-bonus2000-at-0990|$g|2400|1|0 bonus 0;$C1;$(S 0)"; echo "$p-bonus2000-at-1990|$g|2400|1|0 bonus 0;$C1;$(S 1)"
 echo "$p-credit3000-at-2990|$g|2400|1|$C1;$(S 2)"; echo "$p-creditnever-at-2990|$g|2400|1|0 extra 0;$C1;$(S 2)"
 echo "$p-credit4000-at-2990|$g|2400|1|0 extra 2;$C1;$(S 2)"; echo "$p-credit4000-at-3990|$g|2400|1|0 extra 2;$C1;$(S 3)"
 echo "$p-credit5000-at-3990|$g|2400|1|0 extra 3;$C1;$(S 3)"; echo "$p-credit5000-at-4990|$g|2400|1|0 extra 3;$C1;$(S 4)"
 echo "$p-two-cocktail-at-0990|$g|9000|9|0 cab 0;$C2;$(S 0);1059 w20FC 153;1059 w20FD 0"; done
 R() { echo "899 w7006 $1;899 w7007 $2"; }
 echo "r-bonus1000-at-0990|2|2400|1|0 dsw 135;$C1;$(R 144 9)"; echo "r-bonus1500-at-0990|2|2400|1|0 dsw 131;$C1;$(R 144 9)"; echo "r-bonus1500-at-1490|2|2400|1|0 dsw 131;$C1;$(R 144 20)"
 for x in "64 16 2000 15" "64 16 2000 25" "32 16 3000 25" "32 16 3000 35" "0 16 4000 35" "0 16 4000 45" "96 16 never 45" "64 0 2000prize 15" "64 0 2000prize 25"; do set -- $x
  echo "r-reward$3-at-${4}00|2|3600|1|0 dsw $((131+$1+$2));$C1;$(R 0 $((16#$4)));1999 w7004 1"; done
 echo "r-two-cocktail-at-0990|2|9000|7|0 dsw 133;0 cocktail 1;$C2;$(R 144 9);899 w7008 144;899 w7009 9"
} | xargs -d '\n' -P${P:-4} -n1 sim/score.sh; echo finished
