#!/bin/sh
# build_checks.sh <folder with rtl/> <object folder> [more options]: checks.cpp for that source.  REAL=1: with 48 MHz as in the core
cd "$(dirname "$0")" || exit 1
R=$1; D=$2; shift 2; [ -f obj/cpu/T80pa.v ] || ./make_cpu.sh || exit 1
mkdir -p $D/src; cp $R/rtl/*.sv $D/src/
[ -n "$REAL" ] && sed -i "s/STEP = 5'd4/STEP = 5'd1/; s/CLOSED = 23'd600000, ALL = 23'd2000000/CLOSED = 23'd2400000, ALL = 23'd8000000/" $D/src/*.sv
verilator --cc --exe --build -j 4 -O3 -MAKEFLAGS OPT_FAST=-O3 -Wno-fatal -Wno-lint -Wno-style --x-initial 0 --x-assign fast --noassert $* --top-module top -Mdir $D -o checks -CFLAGS "-O3 -march=native" \
	tb.vlt top.sv $D/src/trivia_board.sv $D/src/trivia_sound.sv $D/src/nb8202.sv $D/src/controls.sv $D/src/dpram.sv $D/src/dpram2.sv obj/cpu/T80pa.v checks.cpp
