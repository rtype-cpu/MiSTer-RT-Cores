#!/bin/bash
# suite.sh <jobs> [names]: MAME captures and comparisons of all tests, on the build VM. Results in res/
cd ~/blockfever; j=$1; shift; mkdir -p res cap
cap() { IFS=: read n f x <<< "$1"; b="BOT=1 MISS=3"; case $n in demo|knob|coins) b=IDLE=1;; p1|gb|gc) b="BOT=1";; long) b="BOT=1 DIE=6350";; longA|down2) b="BOT=1 SEED=6";; esac
 [ -e cap/$n.bin ] || sim/mcap.sh $n $f EV=sim/ev/$n $b PIX=$x > res/$n.cap 2>&1; }
one() { cap "$1"; IFS=: read n f x <<< "$1"
 docker run --rm --cpus 1 --name bft_$n -u $(id -u) -v $PWD:/w -w /w --entrypoint sim/obj_fast/tb jtsim-flip2 rom/img.bin cap/$n.bin $f pk=$x > res/$n 2>&1; tail -1 res/$n; }
export -f one cap
L="long:7200:20 longA:2400:5 p2:2400:5 p1:1800:5 gb:1800:5 demo:1500:5 d_down:1500:9 d_flash:1500:9 gc:900:5 d_replay:900:9 d_serv:900:9 d_pts16:600:9 d_pts12:600:9 d_pts8:600:9 d_liv6:600:9 d_liv5:600:9 d_liv4:600:9 coins:600:5 knob:300:5"
[ $# -gt 0 ] && L="$*"
printf "%s\n" $L | xargs -P $j -I{} bash -c "${W:-one} {}"
