#!/bin/sh
# top.sh [2]: 2 = with the double clock of the real core, in obj_top2
M=${1:-1}; O=obj_top; [ $M = 1 ] || O=obj_top$M
cd "$(dirname "$0")" && verilator --cc --exe --build -j 2 -O3 -MAKEFLAGS OPT_FAST=-O3 -CFLAGS "-O3 -march=${MARCH:-x86-64-v2} -DMUL=$M" -GM=$M -Wno-fatal -Wno-lint -Wno-style --x-initial 0 --noassert --top-module top -I../rtl -Mdir $O -o tb \
	tb.vlt top.sv ../rtl/controls.sv ../rtl/ron2_board.sv ../rtl/ron2_timing.sv ../rtl/shorter.sv ../rtl/ron2_sound.sv ../rtl/i8035.sv ../rtl/jt49/*.v ../rtl/dpram.sv obj/cpu/T80pa.v tb_top.cpp > $O.log 2>&1 || { grep -i error $O.log | head; exit 1; }
