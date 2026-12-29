#!/bin/bash
# run.sh <set> <folder> <frames> [key=value ...]   simulation with MAME's timing and MAME's changes of the program
# D=8 for 8 clocks for a dot, MCU=1 for the unchanged program, BOARD=1 for the timing of the board
cd "$(dirname "$0")/../.." || exit 1
S=$1 O=$2 N=$3; shift 3
case $S in route16*) G=0;; routex*) G=1;; stratvox*) G=2;; speakres*) G=3;; *) G=4;; esac
case $S in
	route16|route16b) P=105:0,106:0,107:0,731:0,732:0,733:0,e9:3a,747:c3,748:56,749:7;;
	route16a) P=e9:3a,754:c3,755:63,756:7,105:0,106:0,107:0,72a:0,72b:0,72c:0;;
	route16c) P=e9:3a,754:c3,755:63,756:7;;
	route16d) P=e9:3a,105:0,106:0,107:0,735:0,736:0,737:0,74b:c3,74c:5a,74d:7;;
esac
mkdir -p $O
core/sim/obj${D:-4}/tb roms/${ROM:-$S}.bin $N $O game=$G $([ -z "$BOARD" ] && echo mame=1) $([ -z "$MCU" ] && [ -n "$P" ] && echo patch=$P) "$@"
