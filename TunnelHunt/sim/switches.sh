#!/bin/sh
# switches.sh core|mame <folder>: eight runs in which every setting of every DIP switch comes up.
# Coins on both chutes, a start, and for the bonus lives a score just below the limit. Then compare.py.
# core: in the simulation container; mame: gives the settings of each run to the command $MAME
i=0; while [ $i -lt 8 ]; do
	c=$((i & 3)); r=$(((i + (i >> 2)) & 3)); l=$((i & 1)); b=$(((3 * i + 1) & 3))
	df=$(((i >> 1 & 3) | (i & 1) << 2 | c << 3)); b4=$((c | r << 2 | l << 4 | b << 5 | (i >> 1 & 1) << 7))
	b3=$(((df & 1) << 4 | (df >> 1 & 1) << 3 | (df & 4) | (df >> 3 & 1) << 1 | df >> 4))
	n=0; f=460; [ $i -lt 4 ] && n=$c && [ $n -gt 0 ] && f=1160
	if [ "$1" = core ]; then objm/tb $ROM $f $2/c$i random=1 nowait=1 ram=1 every=20 b4=$b4 b3=$b3 script=scripts/coins$n.txt log=$2/c$i.log
	else $MAME FRAMES=$f OUT=$2/m$i B4=$b4 B3=$b3 PICS=20 SCRIPT=/w/work/sim/scripts/coins$n.txt >/dev/null 2>&1 < /dev/null; echo "run $i b4 $b4 b3 $b3"; fi
	i=$((i + 1))
done
