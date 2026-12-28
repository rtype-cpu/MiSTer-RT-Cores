#!/bin/sh
# Needs Verilator 5 and GHDL 4. The result is sim/obj/tb, or obj4/tb and obj8/tb (build.sh 4, build.sh 8:
# the clocks of the FPGA). obj/tb only fits mame=1, the others are for the board's own timing
cd "$(dirname "$0")" || exit 1
D=${1:-2}; O=obj; [ $D = 2 ] || O=obj$D
[ -f obj/cpu/T65.v ] || ./make_cpu.sh || exit 1
one() { verilator --cc --exe --build -j 3 -O3 -MAKEFLAGS "OPT_FAST=-O3 OPT_SLOW=-O2 OPT_GLOBAL=-O2" -Wno-fatal -Wno-lint -Wno-style --x-initial 0 -GDOT=$D \
	--top-module top -Mdir $O -o tb --x-assign fast --noassert --output-split 0 -CFLAGS "-march=native -DDOT=$D $1" -LDFLAGS "$1" -Wno-MULTIDRIVEN \
	tb.vlt top.sv ../rtl/*.sv ../rtl/mc6809is.v ../rtl/jt49/*.v obj/cpu/T65.v tb.cpp; }
# with ROM=image a short run tells the compiler what matters, which makes the simulation faster
if [ -n "$ROM" ]; then
	P=$PWD/$O/prof; rm -rf $P; one "-fprofile-generate -fprofile-update=single -fprofile-dir=$P" && $O/tb $ROM 25 $O/x mame=1 && rm -f $O/*.o $O/*.a $O/tb && one "-fprofile-use=$P -fprofile-partial-training -Wno-missing-profile"
else one ""; fi
