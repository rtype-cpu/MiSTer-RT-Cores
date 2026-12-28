#!/bin/sh
# Needs Verilator 5 and GHDL 4. The result is sim/obj/tb
# ARCH= ./build.sh makes one that also runs on other machines.
# PGO=-fprofile-generate, a short run, then PGO=-fprofile-use makes a faster one (build_job.sh).
cd "$(dirname "$0")" || exit 1
[ -f obj/cpu/T80pa.v ] || ./make_cpu.sh || exit 1
verilator --cc --exe --build -j 4 -O3 -MAKEFLAGS OPT_FAST=-O3 -Wno-fatal -Wno-lint -Wno-style --x-initial 0 \
	--top-module top -Mdir obj -o tb --x-assign fast --noassert -CFLAGS "-O3 ${ARCH--march=native} $PGO" -LDFLAGS "$PGO" \
	-Wno-MULTIDRIVEN tb.vlt top.sv ../rtl/board.sv ../rtl/video_timing.sv ../rtl/video.sv ../rtl/sound_mix.sv ../rtl/jt49/*.v ../rtl/dpram.sv obj/cpu/T80pa.v tb.cpp
