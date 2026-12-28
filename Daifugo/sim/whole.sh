#!/bin/sh
# whole.sh [BIG]: makes obj_whole/tb (12 MHz, fast) or obj_whole_big/tb: the source as Quartus gets it, 48 MHz. After build.sh or make_cpu.sh
cd "$(dirname "$0")" || exit 1
[ -f obj/cpu/T80pa.v ] || ./make_cpu.sh || exit 1
D=obj_whole; X=; S=../rtl/daifugo_board.sv
if [ "$1" = BIG ]; then D=obj_whole_big; X="+define+BIG -CFLAGS -DBIG"; mkdir -p $D; sed 's/`ifdef VERILATOR/`ifdef NOT_HERE/' ../rtl/daifugo_board.sv > $D/daifugo_board.sv; S=$D/daifugo_board.sv; fi
verilator --cc --exe --build -j 4 -O3 -MAKEFLAGS OPT_FAST=-O3 -Wno-fatal -Wno-lint -Wno-style --x-initial 0 --x-assign fast --noassert $X --top-module whole -Mdir $D -o tb -CFLAGS "-O3 -march=native -std=c++17" \
	whole.vlt whole.sv $S ../rtl/controls.sv ../rtl/daifugo_timing.sv ../rtl/jt49/*.v ../rtl/iomcu.sv ../rtl/dpram.sv obj/cpu/T80pa.v tb_whole.cpp
