#!/bin/sh
# test_options.sh <rom image>: flip, pause, picture position and edges, with 700 pictures of the demo each
R=$(realpath "$1"); cd "$(dirname "$0")" || exit 1
export R; T=$PWD/obj/tb; O=$PWD/obj_options; rm -rf "$O"; mkdir -p "$O"; cd "$O" || exit 1
P="freeze=1 first=600 every=33"
printf '640 pause 1\n650 pause 0\n' > pause.txt
{
	echo "a 700 $P log=a.log"
	echo "flip 700 $P flip=1"
	echo "wide 700 $P wide=1"
	echo "wideflip 700 $P wide=1 flip=1"
	echo "pause 710 first=638 every=1 script=pause.txt log=pause.log"
	for h in -8 -1 1 7; do echo "h$h 700 $P hadj=$h"; done
	for v in -8 -1 1 7; do echo "v$v 700 $P vadj=$v"; done
} | xargs -P 4 -L 1 sh -c 'n=$1; f=$2; shift 2; "$0" "$R" $f $n $@ > $n.txt' "$T"
exec python3 ../test_options.py
