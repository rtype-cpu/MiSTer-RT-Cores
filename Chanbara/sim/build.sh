#!/bin/sh
# Needs Verilator 5. The result is sim/obj/tb. MAME_BUSY=1 makes sim/obj_mame/tb with the busy flag as in MAME
B=${MAME_BUSY:-0}; D=obj; [ $B = 1 ] && D=obj_mame
cd "$(dirname "$0")" || exit 1
verilator --cc --exe --build -j 4 -O3 -MAKEFLAGS OPT_FAST=-O3 -Wno-fatal -Wno-lint -Wno-style -Wno-TIMESCALEMOD --x-initial 0 --x-assign fast --noassert \
	--top-module board -Mdir $D -GMAME_BUSY=$B -o tb -CFLAGS "-O3 -march=native" tb.vlt ../rtl/board.sv ../rtl/video.sv ../rtl/video_timing.sv \
	../rtl/dpram.sv ../rtl/mc6809/*.v ../rtl/jt12/*.v ../rtl/jt49/*.v tb.cpp
