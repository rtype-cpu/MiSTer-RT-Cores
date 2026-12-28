#!/bin/bash
# reward.sh: last life, score near a reward limit: what comes at the end of the game
cd ~/rotaryfighter
printf '%s\n' "64 16 25" "64 16 15" "32 16 25" "32 16 35" "0 16 35" "0 16 45" "96 16 45" "64 0 25" "64 0 15" | xargs -P4 -L1 sh -c 'x=$(OBJ=obj3 TO=600 sim/tb.sh 2 cap/r-play1.bin 3600 fdsw=$((131+$0+$1)) pokeat=700 lo=0 hi=$((0x$2)) lvat=2000 | grep "^  pic" | tail -n +4 | tail -4); echo "== reward bits $0, credit bit $1, score $2""00
$x"'
