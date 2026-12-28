#!/bin/bash
# Short proof before a long run: both players, the same rules, and the counters with forced faults.
cd "$(dirname "$0")" || exit 1
./long.sh core t60 2000 auto=1 rec=long/t60/auto.txt
./long.sh core t60r 2000 auto=1 rec=long/t60r/auto.txt rate=1
./long.sh mame m60 2000 AUTO=1
./long.sh core tf 2000 auto=1 rec=long/tf/auto.txt script=sim/scripts/faults.txt
