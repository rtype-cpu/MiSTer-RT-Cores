#!/bin/bash
# more.sh flip|two|pause|coins|jump|position <ROM image> <output folder>
# The core with its own timing, against itself: with and without Flip Screen, pauses, moving H and V Position.
#   flip      30 s of play, every picture              two    the same with two players at a table
#   pause     100 pauses, scripts/pause_100.txt        coins, jump   pauses while Freeze Protection holds an interrupt
#   position  H and V Position change while the game runs; sync.sh does it with the picture counters alone
# Each pair of runs goes in parallel. flip has to be done before pause and position.
cd "$(dirname "$0")" || exit 1
R=$2; O=$3; TB=${TB:-obj/tb}; mkdir -p "$O"
run() { n=$1; f=$2; shift 2; mkdir -p "$O/$n"; $TB "$R" $f "$O/$n/r" fix=1 trace=1 log="$O/$n/r.log" "$@" > "$O/$n/out" 2>&1; }
D=script=scripts/drive.txt; N=every=100000
case $1 in
flip|two)
	[ $1 = flip ] && s="2520 $D" || s="1700 script=scripts/two.txt"
	for x in 0 1; do run $1$x $s flip=$x ram=2 first=721 every=1 draw="$O/$1$x/r.draw" & done; wait
	./compare_flip.py "$O/${1}0/r" "$O/${1}1/r" $TB "$R" "$O/cmp_$1" ;;
pause)
	run pause 2520 $D $N pauses=scripts/pause_100.txt; ./compare_pause.py "$O/flip0/r.log" "$O/pause/r.log" ;;
coins|jump)
	[ $1 = coins ] && s="640 script=scripts/credits.txt jump=scripts/jump_coins.txt" || s="1480 $D jump=scripts/jump_drive.txt"
	run ${1}0 $s $N nopause=1 & run ${1}1 $s $N & wait; ./compare_pause.py "$O/${1}0/r.log" "$O/${1}1/r.log" ;;
position)
	run position 1500 $D check=1 wander=1 mean=150000 first=30 every=30; ./compare_pause.py "$O/flip0/r.log" "$O/position/r.log" 1500; grep times "$O/position/out" ;;
esac
