#!/bin/sh
# build_core.sh <folder> <rtl folder> [verilator options]: test bench tb_core for the core at its real clock
cd "$(dirname "$0")" || exit 1
D=$1 R=$2; shift 2
exec verilator --cc --exe --build -j 2 -O3 -MAKEFLAGS OPT_FAST=-O3 -Wno-fatal -Wno-lint -Wno-style --x-initial 0 --x-assign fast --noassert --top-module top_core \
	-Mdir "$D" -o tb_core -CFLAGS "-O3 -march=native" "$@" "$PWD/core.vlt" "$PWD/top_core.sv" "$R"/clocks.sv "$R"/controls.sv \
	"$R"/strikebowling_board.sv "$R"/video_timing.sv "$R"/dpram.sv "$R"/cpu8080.sv "$R"/jt49/*.v "$PWD/tb_core.cpp"
