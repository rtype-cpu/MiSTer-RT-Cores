#!/bin/sh
# Needs Verilator 5. The result is sim/obj/tb
cd "$(dirname "$0")" || exit 1
verilator $VFLAGS --cc --exe --build -j 4 -O3 -Wno-fatal -Wno-lint --x-assign 0 --x-initial 0 \
	--top-module astrof_board -Mdir ${OBJ:-obj} -o tb -CFLAGS "-O2" \
	../rtl/astrof_board.sv ../rtl/video_timing.sv ../rtl/sound.sv ../rtl/dpram.sv ../rtl/cpu6502.v ../rtl/alu6502.v tb.cpp
