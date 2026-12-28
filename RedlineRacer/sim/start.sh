#!/bin/bash
# start.sh <old sdram.sv or -> [RL]: start_tb.sv for the old and the new source, needs Verilator 5
cd "$(dirname "$0")"; mkdir -p obj_st
for s in old new; do
	F=../rtl/sdram.sv; O=; [ $s = old ] && { [ "$1" = - ] && continue; F=$1; O=-DOLDS; }
	k=0; echo "== $s"
	# lock at once; 0.1 ms, 1 ms (longest by the data sheet) and 2 ms; chip that never ran; lock lost during the start; lock lost after it
	for c in "0 0 0 0" "5730 5730 0 0" "57270 57270 0 0" "114540 114540 0 0" "57270 57270 0 1" "30000 30000 100000 0" "0 0 400000 0"; do
		set -- "$1" "$2" $c; k=$((k+1))
		verilator --binary -j 1 --timing -Wno-fatal -Wno-lint -Wno-style -Wno-WIDTH -Wno-MULTIDRIVEN --top-module start_tb -Mdir obj_st/$s$k $O ${2:+-D$2} -GDEAF=$3 -GLOCK=$4 -GGLITCH=$5 -GCOLD=$6 start_tb.sv sdram_strict.sv $F > obj_st/$s$k.txt 2>&1 || { grep -m5 -i error obj_st/$s$k.txt; continue; }
		obj_st/$s$k/Vstart_tb | grep -E "RESULT|clock [0-9]+ \(" 
	done
done
