#!/bin/sh
# Needs Verilator 5 and GHDL 4. The result is sim/obj/tb
# OBJ=<other folder> DEFS=-DCLASH_TEST: memories as rtl/dpram.sv describes for that test
cd "$(dirname "$0")" || exit 1
# The Z80 is converted again whenever its sources are not those it was made from.
now=$(cat ../rtl/T80/*.vhd make_cpu.sh | md5sum)
if [ ! -f obj/cpu/T80pa.v ] || [ "$(cat obj/cpu/from 2>/dev/null)" != "$now" ]; then ./make_cpu.sh && echo "$now" > obj/cpu/from || exit 1; fi
O=${OBJ:-obj}; mkdir -p "$O"
# The second pass uses what the compiler learned from a short run, which makes it twice as fast.
make_it() { verilator --cc --exe --build -j 4 -O3 -MAKEFLAGS OPT_FAST=-O3 -Wno-fatal -Wno-lint -Wno-style --x-initial 0 \
	--top-module top -Mdir "$O" $DEFS -o tb --x-assign fast --noassert -CFLAGS "-O3 -march=native $1" -LDFLAGS "$1" \
	-Wno-MULTIDRIVEN tb.vlt top.sv ../rtl/board.sv ../rtl/sound.sv ../rtl/engine.sv ../rtl/video.sv ../rtl/jt49/*.v ../rtl/dpram.sv obj/cpu/T80pa.v tb.cpp; }
if [ -n "$1" ]; then
	rm -rf "$O"/*.o "$O"/*.a "$O"/*.gcda "$O"/tb; make_it -fprofile-generate || exit 1
	mkdir -p "$O/learn"; "./$O/tb" "$1" 3 "$O/learn" mame=1 > /dev/null; "./$O/tb" "$1" 2 "$O/learn" > /dev/null
	rm -f "$O"/*.o "$O"/*.a "$O"/tb; make_it "-fprofile-use -fprofile-correction -Wno-missing-profile"
else make_it; fi
