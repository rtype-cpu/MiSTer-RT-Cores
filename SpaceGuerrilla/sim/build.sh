#!/bin/sh
# Needs Verilator 5 and GHDL 4. The result is sim/obj/tb, with a quarter of the clocks of the real core
# (parameter STEP). "build.sh 1" makes sim/obj1/tb with all of them.
# "build.sh 4 <rom image>" first runs a few seconds of the game, so that the compiler can make it faster.
cd "$(dirname "$0")" || exit 1
S=${1:-4}; O=obj; [ "$S" = 1 ] && O=obj1
[ -f obj/cpu/T80pa.v ] || ./make_cpu.sh || exit 1
b() { rm -f $O/*.o $O/*.a $O/*.gch $O/tb; verilator --cc --exe --build -j 4 -O3 -MAKEFLAGS OPT_FAST=-O3 -Wno-fatal -Wno-lint -Wno-style --x-assign fast --x-initial 0 --noassert \
	-GSTEP="$S" -I../rtl --top-module board -Mdir $O -o tb -CFLAGS "-O3 -march=native -DSTEP=$S $1" -LDFLAGS "-O3 $1" \
	tb.vlt ../rtl/board.sv ../rtl/video_timing.sv ../rtl/dpram.sv ../rtl/sound.sv ../rtl/sn76477.sv obj/cpu/T80pa.v tb.cpp; }
if [ -n "$2" ]; then
	export CCACHE_DISABLE=1; rm -f $O/*.gcda; mkdir -p $O/prof
	b "-fprofile-generate" && ./$O/tb "$2" 200 $O/prof mame=1 && b "-fprofile-use -fprofile-partial-training -Wno-missing-profile"
else b ""; fi
