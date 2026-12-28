#!/bin/bash
# suite.sh <jobs> [names]: MAME captures and comparisons of all tests, on the build VM. Results in res/
cd ~/mmagic/v2; j=$1; shift; mkdir -p res cap
cap() { IFS=: read n f x <<< "$1"; b="BOT=1 MISS=3"; case $n in demo|coins) b=IDLE=1;; p1) b="BOT=1 SEED=2";; long*|d_b*) b="BOT=1 SEED=4";; d_serv) b="BOT=1 SEED=6";; esac
 [ -e cap/$n.bin ] || sim/mcap.sh $n $f EV=sim/ev/$n $b PIX=$x > res/$n.cap 2>&1; }
one() { cap "$1"; IFS=: read n f x <<< "$1"
 docker run --rm --cpus 1 --name mmt_$n -u $(id -u) -v $PWD:/w -w /w --entrypoint sim/obj_fast/tb jtsim-flip2 rom/img.bin cap/$n.bin $f pk=$x > res/$n 2>&1; cat res/$n; }
export -f one cap
L="d_b30:26000:50 d_b20:14400:40 d_b15:11000:40 p2:4800:10 d_serv:4800:10 p1:2400:5 demo:1200:5 coins:900:5 d_l4:3600:20 d_l5:3600:20 d_l6:3600:20"
[ $# -gt 0 ] && L="$*"
printf "%s\n" $L | xargs -P $j -I{} bash -c "${W:-one} {}"
