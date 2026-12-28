#!/bin/sh
# Needs Verilator 5. The result is sim/obj/tb
cd "$(dirname "$0")" || exit 1
verilator --cc --exe --build -O3 -Wno-fatal -Wno-lint --x-assign 0 --x-initial 0 \
	--top-module warpwarp_board -Mdir obj -o tb -CFLAGS "-O2" \
	../rtl/warpwarp_board.sv ../rtl/video_timing.sv ../rtl/overlay.sv ../rtl/sound.sv ../rtl/dpram.sv ../rtl/cpu8080.sv tb.cpp
