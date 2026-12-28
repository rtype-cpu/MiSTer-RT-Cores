#!/bin/sh
# Needs Verilator 5. The result is sim/obj/tb
cd "$(dirname "$0")" || exit 1
verilator --cc --exe --build -j 4 -O3 -MAKEFLAGS OPT_FAST=-O3 -Wno-fatal -Wno-lint -Wno-style --x-initial 0 \
	--top-module top -Mdir obj -o tb --x-assign fast --noassert -CFLAGS "-O3 -march=native" \
	tb.vlt top.sv ../rtl/board.sv ../rtl/i8085.sv ../rtl/i8035.sv ../rtl/sn76496.sv ../rtl/video_timing.sv ../rtl/video.sv ../rtl/dpram.sv tb.cpp
