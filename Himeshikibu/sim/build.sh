#!/bin/sh
# Needs Verilator 5 and GHDL 4. The result is sim/obj/tb
cd "$(dirname "$0")" || exit 1
[ -f obj/cpu/T80pa.v ] || ./make_cpu.sh || exit 1
verilator --cc --exe --build -j 4 -O3 -MAKEFLAGS OPT_FAST=-O3 -Wno-fatal -Wno-lint -Wno-style -Wno-MULTIDRIVEN --x-initial 0 --x-assign fast --noassert \
	--top-module top -Mdir obj -o tb -CFLAGS "-O3 -march=native" tb.vlt top.sv sdram_model.sv ../rtl/board.sv ../rtl/video.sv ../rtl/video_timing.sv \
	../rtl/sprite_rom.sv ../rtl/dpram.sv ../rtl/controls.sv ../rtl/coins.sv ../rtl/jt12/*.v ../rtl/jt49/*.v obj/cpu/T80pa.v tb.cpp
