#!/bin/sh
# Needs Verilator 5 and GHDL 4. The result is sim/obj/tb
cd "$(dirname "$0")" || exit 1
[ -f obj/cpu/T80pa.v ] || ./make_cpu.sh || exit 1
verilator --cc --exe --build -j 4 -O3 -Wno-fatal -Wno-lint -Wno-style --x-assign 0 --x-initial 0 \
	-GSTEP=4 --top-module tristar_board -Mdir obj -o tb -CFLAGS "-O3 -march=native" \
	tb.vlt ../rtl/tristar_board.sv ../rtl/video_timing.sv ../rtl/coin_queue.sv ../rtl/dpram.sv ../rtl/jt49/*.v obj/cpu/T80pa.v tb.cpp
