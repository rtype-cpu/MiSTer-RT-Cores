#!/bin/sh
# Needs Verilator 5 and GHDL 4. The result is sim/obj/tb
cd "$(dirname "$0")" || exit 1
[ -f obj/cpu/T80pa.v ] || ./make_cpu.sh || exit 1
verilator --cc --exe --build -j 4 -O3 -Wno-fatal -Wno-lint -Wno-style --x-initial 0 \
	--top-module wiping_board -Mdir obj -o tb --x-assign fast --noassert --savable -CFLAGS "-O3 -march=native" \
	tb.vlt ../rtl/wiping_board.sv ../rtl/video_timing.sv ../rtl/sound.sv ../rtl/dpram.sv obj/cpu/T80pa.v tb.cpp
