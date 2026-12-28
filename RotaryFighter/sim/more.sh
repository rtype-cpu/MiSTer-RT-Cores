#!/bin/bash
# more.sh: longer two player captures with 3 lives, so that both players get their turn
cd ~/rotaryfighter; mkdir -p ev; C="300 coin 1;306 coin 0;330 coin 1;336 coin 0;345 start2 1;351 start2 0"
printf '%s\n' "r-two3-cocktail|2|9000|7|0 dsw 129;0 cocktail 1;$C" "r-two3-upright|2|9000|8|0 dsw 131;$C" "s0-two3-cocktail|0|9000|9|0 cab 0;$C" "s1-two3-cocktail|1|9000|9|0 cab 0;$C" | while read l; do
 IFS='|' read -r n g f bot e <<<"$l"; tr ';' '\n' <<<"$e" > ev/$n; r=(sstrangr sstrangr2 rotaryf)
 [ -s cap/$n.bin ] || sim/mcap.sh ${r[$g]} $n $f PIX=20 BOT=$bot BOT0=380 EV=/w/ev/$n; done
