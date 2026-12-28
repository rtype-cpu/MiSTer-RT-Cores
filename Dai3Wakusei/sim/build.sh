#!/bin/sh
# Needs Verilator 5 and GHDL 4. The result is sim/obj/tb
cd "$(dirname "$0")" || exit 1
[ -f obj/cpu/T80pa.v ] || ./make_cpu.sh || exit 1
verilator --cc --exe --build -j 4 -O3 -Wno-fatal -Wno-lint -Wno-style --x-assign 0 --x-initial 0 \
	-GSTEP=4 -I../rtl --top-module siv01_board -Mdir obj -o tb -CFLAGS "-O3 -march=native" \
	tb.vlt ../rtl/siv01_board.sv ../rtl/video_timing.sv ../rtl/dpram.sv ../rtl/sound.sv ../rtl/sn76477.sv obj/cpu/T80pa.v tb.cpp
