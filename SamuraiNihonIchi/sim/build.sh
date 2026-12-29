#!/bin/sh
# Needs Verilator 5 and GHDL 4. The result is sim/obj/tb
# build.sh checks: the checks of tb_checks.cpp, in sim/obj_checks/tb_checks
cd "$(dirname "$0")" || exit 1
T=tb O=obj; [ "$1" = checks ] && T=tb_checks O=obj_checks
[ -f obj/cpu/T80pa.v ] || ./make_cpu.sh || exit 1
verilator --cc --exe --build -j 0 -O3 -MAKEFLAGS OPT_FAST=-O3 -Wno-fatal -Wno-lint -Wno-style --x-initial 0 \
	--top-module top -Mdir $O -o $T --x-assign fast --noassert -CFLAGS "-O3 -march=native" \
	-Wno-MULTIDRIVEN tb.vlt top.sv ../rtl/board.sv ../rtl/controls.sv ../rtl/video_timing.sv ../rtl/video.sv ../rtl/jt49/*.v ../rtl/dpram.sv obj/cpu/T80pa.v $T.cpp
